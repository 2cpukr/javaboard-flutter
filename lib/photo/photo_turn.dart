import 'dart:math';
import 'dart:typed_data';
import 'dart:ui' as ui;

/// 돌릴 수 있는 사진(JPEG·PNG)인지. 움직이는 GIF는 돌리면 멈추므로 뺍니다.
bool canTurnPhoto(List<int> bytes) => _isJpeg(bytes) || _isPng(bytes);

/// 사진을 오른쪽으로 90도씩 [quarters]번 돌립니다. 읽지 못하는 사진이면 null.
/// JPEG는 사진에 적는 방향(EXIF)만 바꾸고 PNG는 손실 없이 다시 그리므로 화질이 그대로입니다.
Future<Uint8List?> turnPhoto(List<int> bytes, int quarters) async {
  final photo = bytes is Uint8List ? bytes : Uint8List.fromList(bytes);
  if (_isJpeg(photo)) return _turnJpeg(photo, quarters % 4);
  if (_isPng(photo)) return _turnPng(photo, quarters % 4);
  return null;
}

bool _isJpeg(List<int> bytes) =>
    bytes.length > 4 && bytes[0] == 0xFF && bytes[1] == 0xD8;

bool _isPng(List<int> bytes) =>
    bytes.length > 8 &&
    bytes[0] == 0x89 &&
    bytes[1] == 0x50 &&
    bytes[2] == 0x4E &&
    bytes[3] == 0x47;

/// EXIF 방향 값: 한 칸 뒤가 오른쪽으로 90도 더 돌린 것.
const _upright = [1, 6, 3, 8];
const _mirrored = [2, 7, 4, 5];

/// 있던 EXIF는 빼고 새 방향만 적은 것을 맨 앞에 넣습니다(촬영 정보는 서버도 지웁니다).
Uint8List? _turnJpeg(Uint8List photo, int quarters) {
  final data = ByteData.sublistView(photo);
  final kept = BytesBuilder(copy: false);
  int? orientation;
  var at = 2;
  // 머리 부분의 조각들: FF, 종류, 길이(2바이트), 내용. SOS(FF DA)부터는 그림입니다.
  while (at + 4 <= photo.length && photo[at] == 0xFF && photo[at + 1] != 0xDA) {
    // 조각 사이를 채운 FF.
    if (photo[at + 1] == 0xFF) {
      at++;
      continue;
    }
    final end = at + 2 + data.getUint16(at + 2);
    if (end > photo.length || end < at + 4) return null;
    final segment = Uint8List.sublistView(photo, at, end);
    if (_isExif(segment)) {
      orientation ??= _orientation(segment);
    } else {
      kept.add(segment);
    }
    at = end;
  }
  if (at + 2 > photo.length || photo[at] != 0xFF) return null;
  final now = orientation ?? 1;
  final turns = _mirrored.contains(now) ? _mirrored : _upright;
  final next = turns[(turns.indexOf(now) + quarters) % 4];
  return (BytesBuilder(copy: false)
        ..add(const [0xFF, 0xD8])
        ..add(_exif(next))
        ..add(kept.takeBytes())
        ..add(Uint8List.sublistView(photo, at)))
      .takeBytes();
}

/// 조각 머리(FF E1, 길이) 뒤가 "Exif\0\0"인지.
bool _isExif(Uint8List segment) =>
    segment[1] == 0xE1 &&
    segment.length >= 10 &&
    String.fromCharCodes(segment, 4, 10) == 'Exif\u0000\u0000';

/// EXIF 조각에 적힌 방향(1~8). 없거나 깨졌으면 null.
int? _orientation(Uint8List segment) {
  const tiff = 10;
  if (segment.length < tiff + 8) return null;
  final data = ByteData.sublistView(segment, tiff);
  final endian = segment[tiff] == 0x49 ? Endian.little : Endian.big;
  final directory = data.getUint32(4, endian);
  if (directory + 2 > data.lengthInBytes) return null;
  final count = data.getUint16(directory, endian);
  for (var i = 0; i < count; i++) {
    final entry = directory + 2 + i * 12;
    if (entry + 12 > data.lengthInBytes) return null;
    if (data.getUint16(entry, endian) != 0x0112) continue;
    final value = data.getUint16(entry + 8, endian);
    return value >= 1 && value <= 8 ? value : null;
  }
  return null;
}

/// 방향 하나만 적은 EXIF 조각.
List<int> _exif(int orientation) => [
      0xFF, 0xE1, 0, 34, // 조각과 길이
      0x45, 0x78, 0x69, 0x66, 0, 0, // Exif
      0x4D, 0x4D, 0, 42, 0, 0, 0, 8, // TIFF(큰 자리 먼저), 목록은 8번째부터
      0, 1, // 하나
      0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0,
      0, 0, 0, 0, // 다음 목록 없음
    ];

Future<Uint8List?> _turnPng(Uint8List photo, int quarters) async {
  try {
    final codec = await ui.instantiateImageCodec(photo);
    final image = (await codec.getNextFrame()).image;
    final sideways = quarters.isOdd;
    final width = sideways ? image.height : image.width;
    final height = sideways ? image.width : image.height;
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder)
      ..translate(width / 2, height / 2)
      ..rotate(quarters * pi / 2)
      ..drawImage(image, ui.Offset(-image.width / 2, -image.height / 2),
          ui.Paint()..filterQuality = ui.FilterQuality.none);
    final picture = recorder.endRecording();
    final turned = await picture.toImage(width, height);
    final data = await turned.toByteData(format: ui.ImageByteFormat.png);
    picture.dispose();
    turned.dispose();
    image.dispose();
    codec.dispose();
    return data?.buffer.asUint8List();
  } catch (_) {
    return null;
  }
}
