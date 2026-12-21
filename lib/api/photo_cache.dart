import 'dart:collection';
import 'dart:typed_data';

/// 받은 사진을 메모리에만 잠깐 둡니다(스크롤로 벗어났다 돌아와도 다시 받지 않게).
/// 모두 합쳐 [maxBytes]를 넘으면 오래 안 본 것부터 버립니다.
class PhotoCache {
  PhotoCache({this.maxBytes = 32 * 1024 * 1024});

  final int maxBytes;
  final _photos = LinkedHashMap<String, Uint8List>();
  int _bytes = 0;

  Uint8List? operator [](String url) {
    final photo = _photos.remove(url);
    if (photo != null) _photos[url] = photo;
    return photo;
  }

  void operator []=(String url, Uint8List photo) {
    _bytes += photo.length - (_photos.remove(url)?.length ?? 0);
    _photos[url] = photo;
    while (_bytes > maxBytes) {
      _bytes -= _photos.remove(_photos.keys.first)!.length;
    }
  }
}
