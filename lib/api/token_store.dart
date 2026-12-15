import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 로그인 토큰을 보관하는 곳.
abstract class TokenStore {
  Future<String?> accessToken();
  Future<String?> refreshToken();

  /// 서버의 AppTokens JSON을 저장합니다.
  Future<void> save(Map<String, dynamic> tokens);
  Future<void> clear();
}

/// 기기의 안전한 저장소(Keychain/Keystore)에 보관합니다.
class SecureTokenStore implements TokenStore {
  static const _storage = FlutterSecureStorage();
  static const _access = 'accessToken';
  static const _refresh = 'refreshToken';

  @override
  Future<String?> accessToken() => _storage.read(key: _access);

  @override
  Future<String?> refreshToken() => _storage.read(key: _refresh);

  @override
  Future<void> save(Map<String, dynamic> tokens) async {
    await _storage.write(key: _access, value: tokens['accessToken'] as String?);
    await _storage.write(
        key: _refresh, value: tokens['refreshToken'] as String?);
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
  }
}

/// 테스트용: 메모리에만 보관합니다.
class MemoryTokenStore implements TokenStore {
  String? _accessToken;
  String? _refreshToken;

  @override
  Future<String?> accessToken() async => _accessToken;

  @override
  Future<String?> refreshToken() async => _refreshToken;

  @override
  Future<void> save(Map<String, dynamic> tokens) async {
    _accessToken = tokens['accessToken'] as String?;
    _refreshToken = tokens['refreshToken'] as String?;
  }

  @override
  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
  }
}
