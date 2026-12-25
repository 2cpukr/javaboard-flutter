import 'dart:async';
import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';

import '../support/fake_server.dart';

/// 브라우저에서 앱 주소로 돌아온 것은 이 앱이 방금 시작한 SNS 로그인일 때만 받습니다. 앱 주소는 아무 앱이나
/// 웹 화면이 열 수 있습니다.
void main() {
  late FakeBrowser browser;
  late Session session;

  /// 서버에 보낸 SNS 로그인·가입 요청("주소의 끝", 본문).
  late List<(String, Map)> sent;

  Future<void> openLogin(WidgetTester tester, {Stream<Uri>? links}) async {
    phone(tester);
    browser = FakeBrowser();
    sent = [];
    session = await sessionWith({
      for (final (path, answer) in [
        (
          'exchange',
          {
            'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
            'member': {'nickname': '나'},
          }
        ),
        ('signup', {'provider': '카카오'}),
      ])
        'POST /api/v1/auth/social/$path': (http.Request req) {
          sent.add((path, jsonDecode(req.body) as Map));
          return answer;
        }
    }, login: false);
    await show(tester, const Scaffold());
    tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(
        builder: (_) => LoginScreen(
            session: session,
            links: links ?? browser.links,
            openBrowser: browser.open)));
    await tester.pumpAndSettle();
  }

  testWidgets('시작하지 않았는데 들어온 주소, 받은 뒤 또 들어온 주소는 쓰지 않는다', (tester) async {
    await openLogin(tester);
    await browser.back(tester, 'code=stranger');
    await browser.back(tester, 'signup=stranger');
    expect(sent, isEmpty);

    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    await browser.back(tester, 'code=mine');
    await browser.back(tester, 'code=stranger');
    expect(sent.single.$2['code'], 'mine');
    expect(session.signedIn, isTrue);
  });

  testWidgets('폰이 앱을 껐다 켜서 남아 있던 옛 주소는 새 로그인으로 받지 않는다', (tester) async {
    // 기기의 앱 링크는 듣기 시작하면 앱을 연 주소부터 줍니다.
    final links = Stream<Uri>.multi((links) {
      links.add(Uri.parse('javaboard://auth?code=old'));
      browser.links.listen(links.add);
    }, isBroadcast: true);
    await openLogin(tester, links: links);
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await browser.back(tester, 'code=new');
    expect(sent.single.$2['code'], 'new');
  });

  testWidgets('로그인 위에 회원가입이 열려 있으면 브라우저를 나중에 연 화면만 받는다', (tester) async {
    await openLogin(tester);
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    // 브라우저에서 그만두고 돌아와 회원가입에서 다시 시작합니다.
    await tester.tap(find.text('회원가입'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('카카오로 가입'));
    await tester.pump();
    await browser.back(tester, 'signup=ticket');
    expect(sent, hasLength(1));

    final challenge = base64Url
        .encode(
            sha256.convert(utf8.encode('${sent.single.$2['verifier']}')).bytes)
        .replaceAll('=', '');
    expect([
      for (final uri in browser.opened)
        uri.queryParameters['challenge'] == challenge
    ], [
      false,
      true
    ]);
    expect(find.byType(RegisterScreen, skipOffstage: false), findsNWidgets(2),
        reason: '회원가입 화면과 그 위의 SNS 가입 화면 하나');
  });
}
