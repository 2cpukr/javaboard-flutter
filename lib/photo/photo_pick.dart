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
  try {
    final photos = camera || !many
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
  }
}
