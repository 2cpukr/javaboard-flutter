import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as image;

import '../api/api_client.dart';

/// 올리기에 너무 큰 사진을 줄입니다. 웹(photo-turn.js)과 같은 규칙으로, [maxBytes]가 넘으면 너비
/// [maxWidth]까지의 JPEG로 바꾸고 그래도 넘으면 화질을 낮춥니다. 서버가 받지 않는 형식(HEIC 등)도 바꿉니다.
/// 움직이는 사진(바꾸면 멈춤)과 읽지 못하는 사진은 그대로 돌려주고, 안 되는 까닭은 서버가 알려 줍니다.
///
/// 처음 값은 글에 넣는 사진입니다: 서버의 처음 한도와, 큰 화면을 찍은 사진의 숫자도 읽을 수 있는 너비.
Future<UploadFile> fitPhoto(UploadFile photo,
    {int maxBytes = 5 * 1024 * 1024, int maxWidth = 3000}) async {
  if (photo.bytes.length <= maxBytes && _accepted(photo.bytes)) return photo;
  try {
    final drawn = await _draw(photo.bytes, maxWidth);
    if (drawn == null) return photo;
    final jpeg = await compute(_encode, (drawn: drawn, maxBytes: maxBytes));
    if (jpeg == null) return photo;
    final dot = photo.name.lastIndexOf('.');
    final name = dot > 0 ? photo.name.substring(0, dot) : photo.name;
    return UploadFile('$name.jpg', jpeg);
  } catch (_) {
    return photo;
  }
}

/// 서버가 받는 사진 형식(JPEG, PNG, GIF, WebP)인지.
bool _accepted(List<int> bytes) => switch (bytes) {
      [0xFF, 0xD8, ...] => true,
      [0x89, 0x50, 0x4E, 0x47, ...] => true,
      [0x47, 0x49, 0x46, 0x38, ...] => true,
      [0x52, 0x49, 0x46, 0x46, _, _, _, _, 0x57, 0x45, 0x42, 0x50, ...] => true,
      _ => false,
    };

typedef _Drawn = ({Uint8List pixels, int width, int height});

/// 이보다 넓은(가로×세로) 사진은 폰의 메모리에 버거워 함께 줄입니다.
const _maxPixels = 16000000;

/// 바로 세워(EXIF 방향) 줄인 점들(RGBA). 비치는 곳은 흰 바탕으로 채웁니다. 움직이는 사진이면 null.
Future<_Drawn?> _draw(List<int> bytes, int maxWidth) async {
  final buffer = await ui.ImmutableBuffer.fromUint8List(
      bytes is Uint8List ? bytes : Uint8List.fromList(bytes));
  final codec = await ui.instantiateImageCodecWithSize(buffer,
      getTargetSize: (width, height) {
    final scale =
        min(1.0, min(maxWidth / width, sqrt(_maxPixels / (width * height))));
    return ui.TargetImageSize(width: max(1, (width * scale).floor()));
  });
  try {
    if (codec.frameCount > 1) return null;
    final photo = (await codec.getNextFrame()).image;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..drawColor(const ui.Color(0xFFFFFFFF), ui.BlendMode.src)
      ..drawImage(photo, ui.Offset.zero, ui.Paint());
    final picture = recorder.endRecording();
    final flat = await picture.toImage(photo.width, photo.height);
    final pixels = await flat.toByteData();
    final drawn = pixels == null
        ? null
        : (
            pixels: pixels.buffer.asUint8List(),
            width: photo.width,
            height: photo.height
          );
    picture.dispose();
    flat.dispose();
    photo.dispose();
    return drawn;
  } finally {
    codec.dispose();
  }
}

/// [maxBytes] 안에 드는 가장 좋은 화질의 JPEG. 없으면 null.
Uint8List? _encode(({_Drawn drawn, int maxBytes}) task) {
  final (:drawn, :maxBytes) = task;
  final photo = image.Image.fromBytes(
      width: drawn.width,
      height: drawn.height,
      bytes: drawn.pixels.buffer,
      numChannels: 4);
  for (final quality in const [92, 80, 65]) {
    final jpeg = image.encodeJpg(photo, quality: quality);
    if (jpeg.length <= maxBytes) return jpeg;
  }
  return null;
}
