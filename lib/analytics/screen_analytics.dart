import 'package:flutter/foundation.dart';

import '../auth/session.dart';

/// 바깥 통계(구글 애널리틱스 등)로 보내는 화면. 사용자가 정한 이 셋뿐이고(2026-12-28), 여기 없는 화면은 보낼 방법이
/// 없습니다: 비밀글, 내 정보, 쪽지, 알림, 로그인, 글쓰기, 검색 등.
enum CountedScreen {
  /// 첫 화면.
  home,

  /// 한 게시판의 글 목록.
  list,

  /// 글 보기.
  post,
}

/// 사이트 앱이 [JavaboardConfig.analytics]에 넣는 바깥 통계. 코어에는 구글 애널리틱스가 들어 있지 않으므로 쓰는
/// 사이트 앱만 그 패키지를 더해 이것을 구현합니다(예: 2cpu-flutter).
abstract class ScreenAnalytics {
  /// 앱을 켤 때 한 번. 지난번에 켜져 있었더라도 끈 채로 시작해야 합니다.
  Future<void> start();

  /// 관리자가 사이트 설정에서 켰는지. 서버의 답을 받은 뒤에만 부릅니다. 끄면 아무것도 모으거나 보내지 않아야 합니다.
  Future<void> turn({required bool on});

  /// 화면 하나를 열었습니다. [title]은 첫 화면, 게시판 이름, 글 제목(사이트가 제목을 보내지 않으면 게시판 이름).
  Future<void> show(CountedScreen screen, String title);
}

/// 연 화면을 [ScreenAnalytics]에 넘깁니다. 관리자가 켰다는 서버의 답이 오기 전에는 들고만 있고, 꺼졌으면 버립니다.
class ScreenCounts {
  ScreenCounts(this._session, this._analytics);

  final Session _session;
  final ScreenAnalytics _analytics;

  /// 서버의 답을 아직 모르면 null.
  bool? _on;
  final _waiting = <(CountedScreen, String)>[];

  /// 앞의 일이 끝난 뒤에 다음 일을 하도록 잇습니다(켜기 전에 화면을 보내지 않게).
  Future<void> _last = Future.value();

  Future<void> start() async {
    try {
      await _analytics.start();
    } catch (e) {
      // 통계가 안 되어도 앱은 그대로 씁니다(구글 서비스가 없는 폰 등).
      debugPrint('통계를 켜지 못함: $e');
      _on = false;
      _waiting.clear();
      return;
    }
    _session.addListener(_sync);
    _sync();
  }

  void _sync() {
    final on = _session.analytics;
    if (on == null || on == _on) return;
    _on = on;
    _then(() => _analytics.turn(on: on));
    if (on) _waiting.forEach(_send);
    _waiting.clear();
  }

  void show(CountedScreen screen, String title) {
    if (_on == null) {
      _waiting.add((screen, title));
    } else if (_on!) {
      _send((screen, title));
    }
  }

  void _send((CountedScreen, String) shown) =>
      _then(() => _analytics.show(shown.$1, shown.$2));

  void _then(Future<void> Function() work) => _last = _last.then((_) async {
        try {
          await work();
        } catch (e) {
          debugPrint('통계: $e');
        }
      });
}
