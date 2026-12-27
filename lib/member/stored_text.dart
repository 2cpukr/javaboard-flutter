import 'package:flutter/widgets.dart';

/// 서버에 저장된 글을 고치는 칸. PC에서 그사이 바꾼 것을 앱에 남은 옛 값으로 되돌리지 않게, 서버의 지금 값을
/// 다시 받으면([renew]) 손대지 않은 칸은 새 값이 되고 회원이 고치던 칸은 그대로입니다.
class StoredText extends TextEditingController {
  String _stored = '';

  /// 저장할 글: 회원이 고쳤으면 칸의 글, 손대지 않았으면 서버의 지금 값([now]).
  String latest(Object? now) => text == _stored ? '${now ?? ''}' : text;

  /// 서버의 지금 값을 받았습니다. [saved]면 이 칸을 방금 저장한 답이라 고친 칸도 그 값이 됩니다.
  void renew(Object? now, {bool saved = false}) {
    final shown = saved ? '${now ?? ''}' : latest(now);
    if (shown != text) text = shown;
    _stored = '${now ?? ''}';
  }
}
