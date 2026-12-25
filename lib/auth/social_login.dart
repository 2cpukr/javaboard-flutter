import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// SNS 로그인 한 번의 확인 값(PKCE). 시작할 때 challenge를 보내고,
/// 끝나고 받은 code를 verifier와 함께 토큰으로 바꿉니다.
class SocialChallenge {
  SocialChallenge([Random? random])
      : verifier = base64Url
            .encode(List.generate(
                32, (_) => (random ?? Random.secure()).nextInt(256)))
            .replaceAll('=', '');

  /// 원래 값(43자). 앱만 알고 있다가 코드를 바꿀 때 보냅니다.
  final String verifier;

  /// 보낼 값: verifier의 SHA-256을 Base64URL로(43자).
  String get challenge => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
}

/// 브라우저가 연 앱 주소(예: javaboard://auth?code=...)에서 결과를 읽습니다: 회원이면 code, 아직
/// 회원이 아니면 signup. [callback]으로 시작하지 않는 주소면 null(우리 것이 아님).
({String? code, String? signup, String? error})? readSignInCallback(
    Uri uri, String callback) {
  final expected = Uri.tryParse(callback);
  if (expected == null ||
      uri.scheme != expected.scheme ||
      uri.host != expected.host ||
      uri.path != expected.path) {
    return null;
  }
  final result = uri.queryParameters;
  return (
    code: result['code'],
    signup: result['signup'],
    error: result['error']
  );
}
