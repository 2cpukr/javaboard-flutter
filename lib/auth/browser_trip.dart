import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:url_launcher/url_launcher.dart';

import 'session.dart';
import 'social_login.dart';

/// 바깥 브라우저에 다녀오는 일 한 번: 주소를 열고, 브라우저가 앱 주소로 돌아오면 그 결과를 넘깁니다. SNS
/// 로그인([SocialBrowser])과 SNS 연동이 함께 씁니다. 다 쓰면 [dispose].
class BrowserTrip {
  BrowserTrip(this.session, {this.links, this.openBrowser});

  final Session session;

  /// 브라우저가 연 앱 주소가 들어오는 곳(테스트에서 바꿈). 기본은 기기의 앱 링크.
  final Stream<Uri>? links;

  /// 주소를 바깥 브라우저로 여는 방법(테스트에서 바꿈).
  final Future<bool> Function(Uri)? openBrowser;

  /// 지금 브라우저에서 돌아오기를 기다리는 쪽과 결과를 받을 곳. 로그인 위에 회원가입이 열려 있어도 브라우저를
  /// 나중에 연 쪽만 받습니다.
  static (BrowserTrip, void Function(BrowserReturn))? _waiting;
  StreamSubscription<Uri>? _links;

  /// [uri]를 열고, 돌아오면 [onReturn]을 한 번 부릅니다. 브라우저를 열지 못했으면 false.
  Future<bool> open(Uri uri, void Function(BrowserReturn) onReturn) async {
    _waiting = null;
    _links ??= (links ?? AppLinks().uriLinkStream).listen(_returned);
    final open = openBrowser ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    var opened = false;
    try {
      opened = await open(uri);
    } catch (_) {}
    // 폰이 앱을 끈 사이에 돌아온 옛 주소는 듣기 시작하자마자 들어옵니다. 브라우저를 연 뒤의 것만 받습니다.
    if (opened) _waiting = (this, onReturn);
    return opened;
  }

  void _returned(Uri uri) {
    final result = readSignInCallback(uri, session.signInCallback);
    final waiting = _waiting;
    if (result == null || waiting == null || waiting.$1 != this) return;
    _waiting = null;
    waiting.$2(result);
  }

  void dispose() {
    if (_waiting?.$1 == this) _waiting = null;
    _links?.cancel();
  }
}
