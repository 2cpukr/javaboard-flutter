import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/consents_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const _form = {
  'consents': [
    {
      'id': 'terms',
      'title': '이용약관',
      'required': true,
      'url': '/policies/terms'
    },
    {
      'id': 'collection',
      'title': '개인정보 수집·이용 동의',
      'required': true,
      'url': '/policies/collection'
    },
    {
      'id': 'marketing',
      'title': '마케팅 정보 수신 동의',
      'required': false,
      'url': '/policies/marketing'
    },
  ],
  'channels': [
    {'id': 'notification', 'label': '알림', 'chosen': false},
    {'id': 'message', 'label': '쪽지', 'chosen': false},
  ],
  'privacyUrl': '/policies/privacy',
};

Future<void> _pumpRegister(WidgetTester tester, List<Map> sent) async {
  tester.view.physicalSize = const Size(800, 2400);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final session = Session(ApiClient(
    baseUrl: 'http://server',
    client: MockClient((req) async {
      if (req.method == 'GET' && req.url.path == '/api/v1/auth/register') {
        return _json(_form);
      }
      if (req.method == 'POST' && req.url.path == '/api/v1/auth/register') {
        sent.add(jsonDecode(req.body) as Map);
        return _json({
          'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
          'member': {'nickname': '새회원'},
          'emailVerification': false,
        }, 201);
      }
      return _json({});
    }),
  ));
  await tester.pumpWidget(MaterialApp(home: RegisterScreen(session: session)));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('가입: 서버가 준 약관을 보이고, 전체 동의면 받을 방법까지 골라 보낸다', (tester) async {
    final sent = <Map>[];
    await _pumpRegister(tester, sent);
    expect(find.text('보기'), findsNWidgets(4)); // 약관 3 + 개인정보처리방침
    expect(find.text('알림'), findsOneWidget);

    await tester.enterText(find.widgetWithText(TextField, '아이디'), 'newbie');
    await tester.enterText(
        find.widgetWithText(TextField, '비밀번호'), 'Pass!word1');
    await tester.tap(find.textContaining('전체 동의'));
    await tester.pump();
    await tester.tap(find.text('가입하기'));
    await tester.pumpAndSettle();

    expect(sent, hasLength(1));
    expect(sent.single['username'], 'newbie');
    expect(sent.single['agreeTerms'], isTrue);
    expect(sent.single['agreeCollection'], isTrue);
    expect(sent.single['over14'], isTrue);
    expect(sent.single['optionalConsents'], ['marketing']);
    expect(
        sent.single['channels'], unorderedEquals(['notification', 'message']));
  });

  testWidgets('가입: 빠진 필수 동의는 보내지 않고 알린다', (tester) async {
    final sent = <Map>[];
    await _pumpRegister(tester, sent);
    await tester.tap(find.text('가입하기'));
    await tester.pump();
    expect(find.text('만 14세 이상만 가입할 수 있습니다.'), findsOneWidget);
    await tester.tap(find.textContaining('만 14세 이상입니다'));
    await tester.tap(find.text('가입하기'));
    await tester.pump();
    expect(find.text('이용약관에 동의해 주세요.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('선택 동의: 마케팅을 끄면 받을 방법도 비우고 저장한다', (tester) async {
    Map? sent;
    final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async {
        sent = jsonDecode(req.body) as Map;
        return _json({'consents': []});
      }),
    ));
    const consent = MyConsent(
      id: 'marketing',
      title: '마케팅 정보 수신 동의',
      agreed: true,
      channels: [
        MarketingChannel(id: 'notification', label: '알림', chosen: true),
        MarketingChannel(id: 'message', label: '쪽지'),
      ],
    );
    await tester.pumpWidget(MaterialApp(
        home: ConsentsScreen(session: session, consents: const [consent])));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(sent, {'agreed': [], 'channels': []});
  });
}
