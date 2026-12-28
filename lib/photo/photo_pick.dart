import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:image_picker_android/image_picker_android.dart';
import 'package:image_picker_platform_interface/image_picker_platform_interface.dart';

import '../api/api_client.dart';

/// 폰의 앨범에서 사진을 고르거나([many]면 여러 장) [camera]면 찍습니다. 앨범 전체를 볼 권한은 묻지 않고,
/// 고른 사진만 받습니다. 못 하면 화면에 그대로 보일 까닭을 던집니다.
Future<List<UploadFile>> pickPhotos(
    {bool camera = false, bool many = true}) async {
  // 안드로이드 15까지는 이렇게 해야 파일 앱이 아니라 앨범이 열립니다.
  final platform = ImagePickerPlatform.instance;
  if (platform is ImagePickerAndroid) platform.useAndroidPhotoPicker = true;
  final picker = ImagePicker();
  var photos = const <XFile?>[];
  try {
    photos = camera || !many
        ? [
            await picker.pickImage(
                source: camera ? ImageSource.camera : ImageSource.gallery,
                requestFullMetadata: false)
          ]
        : await picker.pickMultiImage(requestFullMetadata: false);
    return [
      for (final photo in photos)
        if (photo != null) UploadFile(photo.name, await photo.readAsBytes()),
    ];
  } catch (_) {
    throw ApiException(
        0,
        camera
            ? '카메라를 쓸 수 없습니다. 카메라 권한을 확인해 주세요.'
            : '사진을 읽지 못했습니다. 다시 골라 주세요.');
  } finally {
    for (final photo in photos.nonNulls) {
      await _dropCopy(photo.path);
    }
  }
}

/// 안드로이드가 사본마다 만드는 폴더의 이름(`캐시 폴더/<UUID>/사진.jpg`).
final _copyFolder = RegExp(r'^[0-9a-f]{8}(-[0-9a-f]{4}){3}-[0-9a-f]{12}$');

/// 폰은 고르거나 찍은 사진을 앱의 임시 폴더에 복사해서 줍니다(앨범의 사진이 아님). 읽은 뒤에 지우지 않으면
/// 고를 때마다 쌓입니다. 폰이 아니면 사본이 아니라 고른 사진 자체라 그대로 둡니다.
Future<void> _dropCopy(String path) async {
  if (defaultTargetPlatform
      case != TargetPlatform.android && != TargetPlatform.iOS) {
    return;
  }
  try {
    final copy = File(path);
    await copy.delete();
    final folder = copy.parent;
    if (_copyFolder.hasMatch(folder.uri.pathSegments
        .lastWhere((name) => name.isNotEmpty, orElse: () => ''))) {
      await folder.delete();
    }
  } catch (_) {
    // 못 지우면 폰이 임시 폴더를 비울 때 없어집니다.
  }
}
