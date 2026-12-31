import 'dart:async';

import 'package:flutter/foundation.dart';

/// 쓰는 글에 AI 요약이 붙을 링크를 넣으면 요약이 언제 나오는지 화면마다 한 번 알립니다(웹의 `link-note.js`와 같은 규칙:
/// 한 줄에 홀로 있는 링크만, 처음부터 있던 링크와 요약하지 않는 사이트는 뺌).
class LinkNote {
  LinkNote({
    required List<String> noSummarySites,
    required String server,
    required String start,
    required this.tell,
  })  : _without = [
          Uri.parse(server).host,
          'youtube.com',
          'youtu.be',
          'tiktok.com',
          ...noSummarySites,
        ],
        _first = _lines(start).toSet();

  static const text = '글을 올리고 10초쯤 뒤 다시 열면 AI\u00a0요약이 보이며, '
      '상황에 따라 AI\u00a0요약이 없을 수도 있습니다.';

  /// 주소를 치는 중에는 알리지 않습니다.
  static const still = Duration(milliseconds: 600);

  /// 알립니다. 지금은 알리지 않을 때(비밀글)면 false.
  final ValueGetter<bool> tell;
  final List<String> _without;
  final Set<String> _first;
  Timer? _timer;
  bool _told = false;

  static Iterable<String> _lines(String text) =>
      text.split('\n').map((line) => line.trim());

  bool _summarised(String line) {
    if (!RegExp(r'^https?://\S+$', caseSensitive: false).hasMatch(line)) {
      return false;
    }
    final host = Uri.tryParse(line)?.host ?? '';
    return host.isNotEmpty &&
        !_without.any((site) => host == site || host.endsWith('.$site'));
  }

  /// 본문이 바뀔 때마다 지금 글([text], 또는 편집기가 알려 준 홀로 있는 주소를 줄마다)을 봅니다.
  void look(String text) {
    if (_told) return;
    _timer?.cancel();
    if (_lines(text)
        .any((line) => !_first.contains(line) && _summarised(line))) {
      _timer = Timer(still, () => _told = tell());
    }
  }

  void close() => _timer?.cancel();
}
