import 'dart:async';

import 'package:flutter/foundation.dart';

import '../auth/session.dart';
import 'push_device.dart';

/// 푸시 알림: 로그인하면 이 폰의 토큰을 서버에 알리고(`/api/v1/me/push`), 온 푸시를 화면에 넘깁니다.
/// 서버가 푸시를 보내지 않거나(Firebase 설정 없음) 회원이 껐으면 폰에 권한을 묻지 않습니다.
class PushAlerts extends ChangeNotifier {
  PushAlerts(this._session, this._device);

  final Session _session;
  final PushDevice _device;
  final _listening = <StreamSubscription<Object?>>[];

  bool _signedIn = false;
  bool _available = false;
  bool _enabled = false;
  bool _allowed = true;

  /// 이 앱에서 켜고 끌 때마다 늘립니다. 그 전에 물은 답은 옛 값이라 버립니다.
  int _turns = 0;
  PushMessage? _waiting;
  void Function(PushMessage)? _onOpened;

  /// 서버가 푸시를 보낼 수 있는지. 아니면 켜고 끄는 칸을 두지 않습니다.
  bool get available => _available;

  /// 회원이 푸시를 켰는지(회원의 모든 기기에 같음).
  bool get enabled => _enabled;

  /// 폰이 이 앱의 알림을 막지 않았는지.
  bool get allowed => _allowed;

  /// 앱을 보고 있을 때 온 푸시.
  Stream<PushMessage> get arrived => _device.arrived;

  Future<void> start() async {
    try {
      await _device.start();
      _listening.add(_device.newTokens.listen((token) {
        if (_signedIn && _enabled && _allowed) _register(token);
      }));
      _listening.add(_device.opened.listen(_open));
      final launched = await _device.launchedBy();
      if (launched != null) _open(launched);
      await _session.started;
    } catch (e) {
      // 푸시가 안 되어도 앱은 그대로 씁니다(구글 서비스가 없는 폰 등).
      debugPrint('푸시를 켜지 못함: $e');
      return;
    }
    _session.addListener(_sync);
    await _sync();
  }

  @override
  void dispose() {
    _session.removeListener(_sync);
    for (final each in _listening) {
      each.cancel();
    }
    super.dispose();
  }

  /// 누른 푸시를 받을 화면. 화면이 뜨기 전에 누른 것(앱을 켠 푸시)은 여기서 바로 넘깁니다.
  set onOpened(void Function(PushMessage)? listener) {
    _onOpened = listener;
    final waiting = _waiting;
    if (listener != null && waiting != null) {
      _waiting = null;
      listener(waiting);
    }
  }

  void _open(PushMessage message) {
    final listener = _onOpened;
    listener == null ? _waiting = message : listener(message);
  }

  /// 로그인하면 등록하고, 로그아웃하면 토큰을 버립니다(서버에 닿지 못한 로그아웃에도 앞 회원의
  /// 알림이 이 폰에 오지 않게).
  Future<void> _sync() async {
    if (_session.signedIn == _signedIn) return;
    _signedIn = _session.signedIn;
    if (!_signedIn) {
      _available = false;
      notifyListeners();
      await _quietly(_device.dropToken);
      return;
    }
    await _quietly(_read);
    notifyListeners();
  }

  /// 회원이 웹이나 다른 폰에서 켜고 껐으면 여기도 따라갑니다. 서버가 푸시를 보내지 않으면 묻지 않습니다.
  Future<void> renew() async {
    if (!_signedIn || !_available) return;
    await _quietly(_read);
    notifyListeners();
  }

  /// 서버의 지금 값을 읽고, 새로 켜졌으면 이 폰을 등록합니다.
  Future<void> _read() async {
    final turns = _turns;
    final status =
        await _session.api.get('/api/v1/me/push') as Map<String, dynamic>;
    if (!_signedIn || turns != _turns) return;
    final connected = _available && _enabled;
    _available = status['available'] == true;
    _enabled = status['enabled'] == true;
    if (_available && _enabled && !connected) await _connect();
  }

  /// 폰에 권한을 묻고 토큰을 등록합니다.
  Future<void> _connect() async {
    _allowed = await _device.askPermission();
    if (!_allowed) return;
    final token = await _device.token();
    if (token != null && _signedIn) await _register(token);
  }

  Future<void> _register(String token) => _quietly(
      () => _session.api.put('/api/v1/me/push/token', {'token': token}));

  /// 켜기·끄기. 서버가 거절하면 그대로 던집니다.
  Future<void> enable(bool on) async {
    _turns++;
    await _session.api.put('/api/v1/me/push', {'enabled': on});
    _turns++;
    _enabled = on;
    if (on) await _quietly(_connect);
    notifyListeners();
  }

  static Future<void> _quietly(Future<void> Function() work) async {
    try {
      await work();
    } catch (e) {
      debugPrint('푸시: $e');
    }
  }
}
