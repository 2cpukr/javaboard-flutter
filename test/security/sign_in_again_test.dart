import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/auth/login_screen.dart';
import 'package:javaboard_app/auth/owner_check.dart';

import '../support/fake_server.dart';

/// 본인 확인은 브라우저가 SNS에 이미 로그인돼 있어도 다시 로그인하게 하고, 그냥 로그인은 그러지 않습니다.
void main() {
  testWidgets('본인 확인의 SNS 로그인만 다시 로그인을 요청한다', (tester) async {
    phone(tester);
    final browser = FakeBrowser();
    final session = await sessionWith({
      'GET /api/v1/me/reauth': {
        'required': true,
        'providers': ['naver'],
        'email': false
      },
    });
    await show(
        tester,
        Scaffold(
            body: OwnerCheck(
                session: session,
                onTicket: (_) {},
                links: browser.links,
                openBrowser: browser.open)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('네이버로 확인'));
    await tester.pump();
    expect(browser.opened.single.queryParameters['again'], 'true');

    await show(
        tester,
        LoginScreen(
            session: await sessionWith({}, login: false),
            links: browser.links,
            openBrowser: browser.open));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('네이버로 로그인'));
    await tester.pump();
    expect(browser.opened.last.queryParameters.keys, ['challenge']);
  });
}
