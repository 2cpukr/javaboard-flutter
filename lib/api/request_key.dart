import 'dart:math';

/// 두 번 되면 안 되는 요청(글, 댓글, 쪽지, 포인트)에 붙이는 값(Idempotency-Key 머리글).
///
/// 답을 받지 못하면(연결 끊김, 느린 서버) 앱은 그 요청이 됐는지 알 수 없습니다. 회원이 같은 내용을 다시 보낼 때
/// 같은 값을 붙이면, 서버는 이미 한 일이면 다시 하지 않고 처음 답을 줍니다. 화면마다 하나씩 두고
/// [ApiClient.postOnce]와 [ApiClient.sendWithFiles]에 넘깁니다.
class RequestKey {
  static final _random = Random.secure();

  String? _value;
  String? _content;

  /// [content]를 보낼 때 붙일 값. 끝나지 않은 같은 내용이면 같은 값, 내용이 바뀌었으면 새 값입니다.
  String forContent(String content) {
    if (_value == null || _content != content) {
      _value = [
        for (var i = 0; i < 16; i++)
          _random.nextInt(256).toRadixString(16).padLeft(2, '0')
      ].join();
      _content = content;
    }
    return _value!;
  }

  /// 답을 받았습니다. 다음에 보내는 것은 내용이 같아도 새 요청입니다.
  void done() {
    _value = null;
    _content = null;
  }
}
