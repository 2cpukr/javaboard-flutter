import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import 'session.dart';
import 'social_login.dart';

/// 바깥 브라우저에서 하는 SNS 로그인 한 번: 브라우저를 열고, 돌아오면 받은 것을 [onCode]나
/// [onSignup]으로 넘깁니다. 로그인·가입과 본인 확인이 함께 씁니다. 다 쓰면 [dispose].
class SocialBrowser {
  SocialBrowser(
    this.session, {
    required this.onCode,
    required this.onSignup,
    required this.onError,
    this.links,
    this.openBrowser,
  });

  final Session session;

  /// 돌아온 코드와, 그 코드를 바꿀 때 함께 보낼 확인 값.
  final Future<void> Function(String code, String verifier) onCode;

  /// 아직 회원이 아닌 SNS 계정일 때: 가입을 이어 갈 티켓과, 함께 보낼 확인 값.
  final Future<void> Function(String ticket, String verifier) onSignup;
  final void Function(String message) onError;

  /// 브라우저가 연 앱 주소가 들어오는 곳(테스트에서 바꿈). 기본은 기기의 앱 링크.
  final Stream<Uri>? links;

  /// 주소를 바깥 브라우저로 여는 방법(테스트에서 바꿈).
  final Future<bool> Function(Uri)? openBrowser;

  /// 지금 브라우저에서 돌아오기를 기다리는 쪽과 그 확인 값. 로그인 위에 회원가입이 열려 있어도 브라우저를
  /// 나중에 연 쪽만 받습니다.
  static (SocialBrowser, SocialChallenge)? _waiting;
  StreamSubscription<Uri>? _links;

  Future<void> open(SocialProvider provider) async {
    final challenge = SocialChallenge();
    _waiting = null;
    _links ??= (links ?? AppLinks().uriLinkStream).listen(_returned);
    final uri = Uri.parse(session.api.resolve(provider.startPath))
        .replace(queryParameters: {'challenge': challenge.challenge});
    final open = openBrowser ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    var opened = false;
    try {
      opened = await open(uri);
    } catch (_) {}
    if (!opened) return onError('브라우저를 열지 못했습니다.');
    // 폰이 앱을 끈 사이에 돌아온 옛 주소는 듣기 시작하자마자 들어옵니다. 브라우저를 연 뒤의 것만 받습니다.
    _waiting = (this, challenge);
  }

  /// 브라우저에서 돌아왔을 때.
  Future<void> _returned(Uri uri) async {
    final result = readSignInCallback(uri, session.signInCallback);
    final waiting = _waiting;
    if (result == null || waiting == null || waiting.$1 != this) return;
    _waiting = null;
    final verifier = waiting.$2.verifier;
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

  void dispose() {
    if (_waiting?.$1 == this) _waiting = null;
    _links?.cancel();
  }
}
