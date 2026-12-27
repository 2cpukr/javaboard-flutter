import 'dart:typed_data';

import 'kept_files.dart';

/// 배너와 아이콘 그림을 앱을 껐다 켜도 남게 기기에 둔 것.
///
/// 누구에게나 같은 그림이고, 그림을 바꾸면 주소도 바뀌므로 한 번 받은 주소는 다시 묻지 않습니다. 회원만 볼 수도 있는
/// 글 속 사진과 팝업 그림은 두지 않습니다.
class PublicPictures {
  PublicPictures(this._files, {this.maxBytes = 100 * 1024 * 1024});

  final KeptFiles _files;

  /// 모두 합쳐 이만큼을 넘으면 오래전에 받은 것부터 지웁니다.
  final int maxBytes;

  /// 지울 것이 있는지는 둔 파일을 모두 봐야 알 수 있어, 켜고 처음 둘 때와 그 뒤 새로 둔 것이 이만큼 쌓일 때만 봅니다.
  static const _trimEvery = 1024 * 1024;
  int _untrimmed = _trimEvery;

  static bool has(Uri address) =>
      address.path.startsWith('/site-images/') ||
      address.path.startsWith('/level-icons/');

  /// 없거나 읽지 못하면 null.
  Future<Uint8List?> read(Uri address) async {
    try {
      return await _files.read('$address');
    } catch (_) {
      return null;
    }
  }

  Future<void> keep(Uri address, Uint8List picture) async {
    try {
      await _files.write('$address', picture);
      _untrimmed += picture.length;
      if (_untrimmed < _trimEvery) return;
      _untrimmed = 0;
      await _files.trim(maxBytes);
    } catch (_) {
      // 두지 못하면 다음에 다시 받습니다.
    }
  }
}
