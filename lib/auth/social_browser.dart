import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import 'session.dart';
import 'social_login.dart';

/// 바깥 브라우저에서 하는 SNS 로그인 한 번: 브라우저를 열고, 돌아오면 받은 코드를 [onCode]로
/// 넘깁니다. 로그인 화면과 본인 확인이 함께 씁니다. 다 쓰면 [dispose].
class SocialBrowser {
  SocialBrowser(
    this.session, {
    required this.onCode,
    required this.onError,
    this.links,
    this.openBrowser,
  });

  final Session session;

  /// 돌아온 코드와, 그 코드를 바꿀 때 함께 보낼 확인 값.
  final Future<void> Function(String code, String verifier) onCode;
  final void Function(String message) onError;

  /// 브라우저가 연 앱 주소가 들어오는 곳(테스트에서 바꿈). 기본은 기기의 앱 링크.
  final Stream<Uri>? links;

  /// 주소를 바깥 브라우저로 여는 방법(테스트에서 바꿈).
  final Future<bool> Function(Uri)? openBrowser;

  SocialChallenge? _challenge;
  StreamSubscription<Uri>? _links;

  Future<void> open(SocialProvider provider) async {
    final challenge = _challenge = SocialChallenge();
    _links ??= (links ?? AppLinks().uriLinkStream).listen(_returned);
    final uri = Uri.parse(session.api.resolve(provider.startPath))
        .replace(queryParameters: {'challenge': challenge.challenge});
    final open = openBrowser ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    var opened = false;
    try {
      opened = await open(uri);
    } catch (_) {}
    if (!opened) onError('브라우저를 열지 못했습니다.');
  }

  /// 브라우저에서 돌아왔을 때.
  Future<void> _returned(Uri uri) async {
    final result = readSignInCallback(uri, session.signInCallback);
    final challenge = _challenge;
    if (result == null || challenge == null) return;
    _challenge = null;
    final code = result.code;
    if (code == null) {
      onError(result.error == 'cancelled'
          ? 'SNS 로그인을 취소했습니다.'
          : 'SNS 로그인을 마치지 못했습니다. 다시 시도해 주세요.');
      return;
    }
    await onCode(code, challenge.verifier);
  }

  void dispose() {
    _challenge = null;
    _links?.cancel();
  }
}
