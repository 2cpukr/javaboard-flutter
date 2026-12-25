import 'package:flutter/foundation.dart';

import 'device_value.dart';

/// 이 기기에서 숨긴 공지(글 번호). 글 목록 위의 "공지 숨기기" 아이콘이 씁니다. 공지마다 기억하므로 한
/// 게시판에서 숨긴 전체 공지는 다른 게시판에서도 안 보이고, 숨긴 뒤에 올라온 공지는 보입니다.
class HiddenNotices extends ChangeNotifier {
  HiddenNotices([DeviceValue? store]) : _store = store ?? HiddenNotices.store;

  /// 테스트에서 바꿔 끼울 수 있는 기본 저장소.
  static DeviceValue store = const StoredValue('hiddenNotices');

  /// 기억하는 수의 한도. 넘으면 먼저 숨긴 것부터 잊습니다.
  static const max = 200;

  final DeviceValue _store;

  /// 숨긴 차례대로.
  final _posts = <int>{};

  bool contains(int post) => _posts.contains(post);

  Future<void> load() async {
    try {
      final kept = await _store.read() ?? '';
      _posts.addAll(kept.split(' ').map(int.tryParse).nonNulls);
    } catch (_) {
      // 저장소를 못 읽으면 숨긴 것 없이 보입니다.
    }
    if (_posts.isNotEmpty) notifyListeners();
  }

  /// [notices]를 모두 숨기거나 모두 다시 보입니다.
  Future<void> hide(Iterable<int> notices, {bool hidden = true}) async {
    hidden ? _posts.addAll(notices) : _posts.removeAll(notices);
    if (_posts.length > max) {
      _posts.removeAll(_posts.take(_posts.length - max).toList());
    }
    notifyListeners();
    try {
      await _store.write(_posts.join(' '));
    } catch (_) {}
  }
}
