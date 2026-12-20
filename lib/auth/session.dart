import 'package:flutter/foundation.dart';

import '../api/api_client.dart';

/// 로그인 상태. 닉네임 등 내 정보(/api/v1/me)를 들고 있습니다.
class Session extends ChangeNotifier {
  Session(this.api);

  final ApiClient api;
  Map<String, dynamic>? _member;

  Map<String, dynamic>? _appInfo;

  Map<String, dynamic>? get member => _member;

  /// 비밀번호 칸에 눈 아이콘(보기)을 둘지: 관리자 설정(GET /api/v1/app의 passwordReveal).
  /// 값이 없거나 불러오지 못하면 켜짐.
  bool get passwordReveal => _appInfo?['passwordReveal'] != false;

  /// 켜진 미니 게임이 있는지(GET /api/v1/app의 miniGames). 있으면 첫 화면에 게임 버튼.
  bool get miniGames => _appInfo?['miniGames'] == true;

  /// 회원가입(POST /api/v1/auth/register). 성공하면 바로 로그인 상태가 되고,
  /// 인증 메일을 보냈는지 돌려줍니다.
  Future<bool> register(Map<String, dynamic> form) async {
    final res =
        await api.post('/api/v1/auth/register', form) as Map<String, dynamic>;
    await api.tokens.save(res['tokens'] as Map<String, dynamic>);
    _member = res['member'] as Map<String, dynamic>;
    notifyListeners();
    return res['emailVerification'] == true;
  }

  /// 앱 설정(GET /api/v1/app)을 불러옵니다. 실패해도 기본값으로 계속합니다.
  Future<void> loadAppInfo() async {
    try {
      final json = await api.get('/api/v1/app');
      if (json is Map<String, dynamic>) {
        _appInfo = json;
        notifyListeners();
      }
    } catch (_) {}
  }

  bool get signedIn => _member != null;
  String get nickname => (_member?['nickname'] as String?) ?? '';

  /// 앱을 켤 때: 저장된 토큰이 아직 쓸 수 있으면 로그인 상태로.
  Future<void> restore() async {
    if (await api.tokens.refreshToken() == null) return;
    try {
      _member = await api.get('/api/v1/me') as Map<String, dynamic>;
    } on ApiException {
      // 로그인 유지 토큰이 거절되면(401) ApiClient가 토큰을 지웁니다. 서버 오류·점검이면
      // 토큰은 두고 다음에 다시 시도합니다.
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
