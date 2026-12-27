import 'package:flutter/foundation.dart';

import '../auth/session.dart';
import 'site_popups.dart' show firstTodayOnDevice;

/// 한 위치([slot]: HOME_TOP, BOARD_TOP, COMMENTS_BOTTOM)의 이미지 배너. 보이는 것은 [SiteBanners]가 합니다.
class SlotBanners extends ChangeNotifier {
  SlotBanners(this._session, this.slot, {this.keep = false});

  static const _name = 'banners';

  final Session _session;
  final String slot;

  /// 받은 배너의 크기를 기기에 두어, 앱을 다시 켤 때 [recall]이 그 자리를 먼저 비우게 할지.
  final bool keep;

  List<Map<String, dynamic>> get all => _all;
  List<Map<String, dynamic>> _all = const [];

  /// 지난번 배너의 자리만 비워 둔 때. 그림은 이번 답이 온 뒤에 보입니다(배너는 물을 때마다 바뀔 수 있음).
  bool get recalled => _recalled;
  bool _recalled = false;

  /// 마지막으로 물은 답이 온 때.
  Future<void> loaded = Future.value();

  /// 몇 번째로 물은 것인지. 늦게 온 앞의 답이 새 답을 덮지 않게 합니다.
  int _asked = 0;
  bool _answered = false;
  bool _disposed = false;

  /// 보였다고 아직 알리지 않은 답의 알릴 주소.
  String? _seenPath;

  /// 5분 안에 물은 것이면 그 답을 씁니다. 당겨서 새로고침하면([fresh]) 새로 묻습니다.
  Future<void> load({bool fresh = false}) => loaded = _load(fresh);

  Future<void> _load(bool fresh) async {
    final turn = ++_asked;
    var banners = _recalled ? const <Map<String, dynamic>>[] : _all;
    try {
      final json = await _session.api.getRecent('/api/v1/banners?slot=$slot',
          fresh: fresh) as Map<String, dynamic>;
      banners =
          ((json['banners'] as List?) ?? const []).cast<Map<String, dynamic>>();
      if (turn != _asked) return;
      _seenPath = json['seenPath'] as String?;
      if (keep) _session.api.keptSite.keep('$_name-$slot', json).ignore();
    } catch (_) {
      // 배너는 없어도 되는 것이라 실패해도 화면을 막지 않습니다. 보던 배너는 두고, 비워 둔 자리는 없앱니다.
      if (turn != _asked) return;
      if (_recalled) banners = const [];
    }
    _answered = true;
    _recalled = false;
    if (_disposed || (banners.isEmpty && _all.isEmpty)) return;
    _all = banners;
    notifyListeners();
  }

  /// 앱을 켤 때 지난번 배너만큼 자리를 비웁니다. 이번 답이 먼저 왔으면 그대로 둡니다.
  Future<void> recall() async {
    final json = await _session.api.keptSite.read('$_name-$slot');
    if (_answered || _disposed) return;
    _all = [
      for (final banner in ((json?['banners'] as List?) ?? const []))
        if (ratio(banner as Map<String, dynamic>) != null) banner
    ];
    _recalled = _all.isNotEmpty;
  }

  /// 그림의 가로/세로. 서버가 크기를 주지 않으면(옛 서버, 알 수 없는 그림) null.
  static double? ratio(Map<String, dynamic> banner) {
    final width = banner['width'], height = banner['height'];
    return width is num && height is num && width > 0 && height > 0
        ? width / height
        : null;
  }

  /// 받은 배너가 화면에 보였다고 서버에 알립니다. 답 하나에 한 번, 배너마다 이 기기에서 하루에 한 번.
  Future<void> tellSeen(DateTime now) async {
    final path = _seenPath;
    if (path == null) return;
    _seenPath = null;
    final first = <String>[];
    for (final banner in _all) {
      final place = '${banner['id']}-$slot';
      if (await firstTodayOnDevice('banner.$place.seen', now)) first.add(place);
    }
    try {
      if (first.isNotEmpty) {
        await _session.api.report('$path?i=${first.join(',')}');
      }
    } catch (_) {
      // 통계라 못 알려도 됩니다.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
