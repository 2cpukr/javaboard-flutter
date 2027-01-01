import 'browser_trip.dart';
import 'session.dart';
import 'signup_models.dart';
import 'social_login.dart';

/// 바깥 브라우저에서 하는 SNS 로그인 한 번: 브라우저를 열고([BrowserTrip]), 돌아오면 받은 것을 [onCode]나
/// [onSignup]으로 넘깁니다. 로그인·가입과 본인 확인이 함께 씁니다. 다 쓰면 [dispose].
class SocialBrowser {
  SocialBrowser(
    this.session, {
    required this.onCode,
    required this.onSignup,
    required this.onError,
    this.again = false,
    Stream<Uri>? links,
    Future<bool> Function(Uri)? openBrowser,
  }) : _trip = BrowserTrip(session, links: links, openBrowser: openBrowser);

  final Session session;
  final BrowserTrip _trip;

  /// 돌아온 코드와, 그 코드를 바꿀 때 함께 보낼 확인 값.
  final Future<void> Function(String code, String verifier) onCode;

  /// 아직 회원이 아닌 SNS 계정일 때: 가입을 이어 갈 티켓과, 함께 보낼 확인 값.
  final Future<void> Function(String ticket, String verifier) onSignup;
  final void Function(String message) onError;

  /// 본인 확인: 브라우저가 SNS에 이미 로그인돼 있어도 SNS가 다시 로그인하게 합니다(서버 javaboard 0.8.67부터).
  final bool again;

  Future<void> open(SocialProvider provider) async {
    final challenge = SocialChallenge();
    final uri = Uri.parse(session.api.resolve(provider.startPath))
        .replace(queryParameters: {
      'challenge': challenge.challenge,
      if (again) 'again': 'true',
    });
    final opened = await _trip.open(
        uri, (result) => _returned(result, challenge.verifier));
    if (!opened) onError(browserNotOpened);
  }

  /// 브라우저에서 돌아왔을 때.
  Future<void> _returned(BrowserReturn result, String verifier) async {
    if (result.code case final code?) {
      await onCode(code, verifier);
    } else if (result.signup case final ticket?) {
      await onSignup(ticket, verifier);
    } else {
      onError(result.error == 'social-unavailable'
          ? '이 SNS 계정으로는 로그인할 수 없습니다. 탈퇴했거나 이용이 제한된 계정, 또는 관리자 계정입니다.'
          : 'SNS 로그인을 마치지 못했습니다. 다시 시도해 주세요.');
    }
  }

  void dispose() => _trip.dispose();
}
