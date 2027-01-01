import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// 마이페이지에서 SNS 연동을 마치고 돌아왔을 때 보일 말. 안 된 까닭은 웹 마이페이지와 같은 말입니다.
String linkResultText(BrowserReturn result) => result.linked
    ? '연동했습니다.'
    : switch (result.error) {
        'taken' => '이미 다른 계정에 연동된 SNS 계정입니다.',
        'linked' => '이미 연동된 SNS입니다. 연동을 해제한 뒤 다시 연동하세요.',
        'unavailable' => '지금은 이 SNS를 연동할 수 없습니다.',
        _ => 'SNS 연동을 완료하지 못했습니다. 다시 시도하세요.',
      };

/// SNS 로그인 한 번의 확인 값(PKCE). 시작할 때 challenge를 보내고,
/// 끝나고 받은 code를 verifier와 함께 토큰으로 바꿉니다.
class SocialChallenge {
  SocialChallenge()
      : verifier = base64Url
            .encode(List.generate(32, (_) => Random.secure().nextInt(256)))
            .replaceAll('=', '');

  /// 원래 값(43자). 앱만 알고 있다가 코드를 바꿀 때 보냅니다.
  final String verifier;

  /// 보낼 값: verifier의 SHA-256을 Base64URL로(43자).
  String get challenge => base64Url
      .encode(sha256.convert(ascii.encode(verifier)).bytes)
      .replaceAll('=', '');
}

/// 브라우저에서 돌아온 결과: 로그인은 회원이면 code, 아직 회원이 아니면 signup, 마이페이지의 SNS 연동은 마쳤으면
/// linked. 안 됐으면 그 까닭(error).
typedef BrowserReturn = ({
  String? code,
  String? signup,
  bool linked,
  String? error
});

const browserNotOpened = '브라우저를 열지 못했습니다.';

/// 브라우저가 연 앱 주소(예: javaboard://auth?code=...)에서 결과를 읽습니다. [callback]으로 시작하지 않는
/// 주소면 null(우리 것이 아님).
BrowserReturn? readSignInCallback(Uri uri, String callback) {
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
    linked: result['linked'] == 'true',
    error: result['error']
  );
}
