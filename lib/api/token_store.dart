import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// 로그인 토큰을 보관하는 곳.
abstract class TokenStore {
  Future<String?> accessToken();
  Future<String?> refreshToken();

  /// 접근 토큰이 끝나는 때. 모르면 null.
  Future<DateTime?> accessUntil();

  /// 서버의 AppTokens JSON을 저장합니다.
  Future<void> save(Map<String, dynamic> tokens);
  Future<void> clear();

  /// [save]할 토큰이 끝나는 때. 폰의 시계가 서버보다 빨라 받자마자 끝난 것으로 보이면, 요청마다 새로 받지 않게 모르는
  /// 것으로 둡니다.
  static DateTime? untilOf(Map<String, dynamic> tokens) {
    final until = DateTime.tryParse('${tokens['accessTokenExpiresAt']}');
    final soon = DateTime.now().add(const Duration(minutes: 1));
    return until != null && until.isAfter(soon) ? until : null;
  }
}

/// 기기의 안전한 저장소(Keychain/Keystore)에 보관합니다.
class SecureTokenStore implements TokenStore {
  static const _storage = FlutterSecureStorage();
  static const _access = 'accessToken';
  static const _refresh = 'refreshToken';
  static const _until = 'accessTokenExpiresAt';

  @override
  Future<String?> accessToken() => _storage.read(key: _access);

  @override
  Future<String?> refreshToken() => _storage.read(key: _refresh);

  /// 요청마다 보므로 저장소에서는 한 번만 읽습니다.
  Future<DateTime?>? _known;

  @override
  Future<DateTime?> accessUntil() => _known ??= _storage
      .read(key: _until)
      .then((until) => until == null ? null : DateTime.tryParse(until));

  @override
  Future<void> save(Map<String, dynamic> tokens) async {
    await _storage.write(key: _access, value: tokens['accessToken'] as String?);
    await _storage.write(
        key: _refresh, value: tokens['refreshToken'] as String?);
    final until = TokenStore.untilOf(tokens);
    _known = Future.value(until);
    await _storage.write(key: _until, value: until?.toIso8601String());
  }

  @override
  Future<void> clear() async {
    await _storage.delete(key: _access);
    await _storage.delete(key: _refresh);
    _known = Future.value();
    await _storage.delete(key: _until);
  }
}

/// 테스트용: 메모리에만 보관합니다.
class MemoryTokenStore implements TokenStore {
  String? _accessToken;
  String? _refreshToken;
  DateTime? _accessUntil;

  @override
  Future<String?> accessToken() async => _accessToken;

  @override
  Future<String?> refreshToken() async => _refreshToken;

  @override
  Future<DateTime?> accessUntil() async => _accessUntil;

  @override
  Future<void> save(Map<String, dynamic> tokens) async {
    _accessToken = tokens['accessToken'] as String?;
    _refreshToken = tokens['refreshToken'] as String?;
    _accessUntil = TokenStore.untilOf(tokens);
  }

  @override
  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _accessUntil = null;
  }
}
