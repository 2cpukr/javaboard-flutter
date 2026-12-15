import 'package:flutter/foundation.dart';

import '../api/api_client.dart';

/// 로그인 상태. 닉네임 등 내 정보(/api/v1/me)를 들고 있습니다.
class Session extends ChangeNotifier {
  Session(this.api);

  final ApiClient api;
  Map<String, dynamic>? _member;

  Map<String, dynamic>? get member => _member;
  bool get signedIn => _member != null;
  String get nickname => (_member?['nickname'] as String?) ?? '';

  /// 앱을 켤 때: 저장된 토큰이 아직 쓸 수 있으면 로그인 상태로.
  Future<void> restore() async {
    if (await api.tokens.refreshToken() == null) return;
    try {
      _member = await api.get('/api/v1/me') as Map<String, dynamic>;
    } on ApiException {
      await api.tokens.clear();
      _member = null;
    } catch (_) {
      // 네트워크 오류: 토큰은 두고 다음에 다시.
    }
    notifyListeners();
  }

  Future<void> login(String username, String password) async {
    final res = await api.post('/api/v1/auth/login', {
      'username': username,
      'password': password,
    }) as Map<String, dynamic>;
    await api.tokens.save(res['tokens'] as Map<String, dynamic>);
    _member = res['member'] as Map<String, dynamic>;
    notifyListeners();
  }

  Future<void> logout() async {
    try {
      await api.post('/api/v1/auth/logout');
    } catch (_) {}
    await api.tokens.clear();
    _member = null;
    notifyListeners();
  }
}
