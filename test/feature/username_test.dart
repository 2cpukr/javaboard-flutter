import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/account_screen.dart';
import 'package:javaboard_app/screens/username_screen.dart';

import '../support/fake_server.dart';

/// 아이디 바꾸기(SNS 가입 때 만들어진 아이디, 한 번)와 본인 확인.
void main() {
  /// 받은 요청을 "METHOD 경로 본문"으로 [log]에 남깁니다.
  Future<Session> session(
    List<String> log, {
    bool hasPassword = false,
    bool changeable = true,
    List<String> providers = const ['kakao'],
    bool email = true,
    http.Response Function(Map<String, dynamic> body)? change,
  }) async {
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: MemoryTokenStore(),
        client: MockClient((req) async {
          final path = req.url.path;
          switch (path) {
            case '/api/v1/app':
              return json({
                'socialProviders': [
                  for (final (id, label) in [
                    ('kakao', '카카오'),
                    ('naver', '네이버')
                  ])
                    {'id': id, 'label': label, 'startPath': '/app/social/$id'}
                ],
              });
            case '/api/v1/auth/login':
              return json({
                'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
                'member': {'nickname': '나', 'username': 'kakao_ab12'}
              });
            case '/api/v1/me/profile':
              return json({
                'profile': {
                  'username': 'kakao_ab12',
                  'nickname': '나',
                  'hasPassword': hasPassword,
                  'usernameChangeable': changeable,
                }
              });
            case '/api/v1/me/reauth':
              return json(
                  {'required': true, 'providers': providers, 'email': email});
          }
          log.add('${req.method} $path ${req.body}'.trim());
          return switch (path) {
            '/api/v1/me/reauth/email' => json(null, 202),
            '/api/v1/me/reauth/sns' ||
            '/api/v1/me/reauth/email/confirm' =>
              json({'reauthTicket': 'ticket', 'expiresInSeconds': 600}),
            '/api/v1/me/username' =>
              change?.call(jsonDecode(req.body) as Map<String, dynamic>) ??
                  json({
                    'profile': {
                      'username': (jsonDecode(req.body) as Map)['username']
                    }
                  }),
            _ => json({}, 404),
          };
        })));
    await session.loadAppInfo();
    await session.login('me', 'pw');
    return session;
  }

  final save = find.widgetWithText(FilledButton, '아이디 바꾸기');
  bool canSave(WidgetTester tester) =>
      tester.widget<FilledButton>(save).onPressed != null;

  Future<void> open(WidgetTester tester, Session session,
      {bool hasPassword = false, Stream<Uri>? links, List<Uri>? opened}) async {
    await tester.pumpWidget(MaterialApp(
        home: UsernameScreen(
            session: session,
            username: 'kakao_ab12',
            hasPassword: hasPassword,
            links: links ?? const Stream.empty(),
            openBrowser: (uri) async {
              opened?.add(uri);
              return true;
            })));
    await tester.pumpAndSettle();
  }

  testWidgets('계정 정보에서 자동으로 만들어진 아이디만 바꾸기로 들어갈 수 있다', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: AccountScreen(
            key: UniqueKey(), session: await session([], changeable: false))));
    await tester.pumpAndSettle();
    expect(find.text('바꾸기'), findsNothing);

    await tester.pumpWidget(MaterialApp(
        home: AccountScreen(key: UniqueKey(), session: await session([]))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('바꾸기'));
    await tester.pumpAndSettle();
    expect(find.text('지금 아이디 kakao_ab12'), findsOneWidget);
  });

  testWidgets('비밀번호가 있으면 비밀번호와 함께 보낸다', (tester) async {
    final log = <String>[];
    final me = await session(log, hasPassword: true);
    await open(tester, me, hasPassword: true);
    expect(find.text('카카오로 확인'), findsNothing);
    await tester.enterText(find.byType(TextField).first, ' newname ');
    await tester.enterText(find.byType(TextField).last, 'pw1');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(log,
        ['PUT /api/v1/me/username {"username":"newname","password":"pw1"}']);
    expect(me.member!['username'], 'newname');
  });

  testWidgets('연동한 SNS로 다시 로그인하면 받은 티켓으로 바꾼다', (tester) async {
    final log = <String>[];
    final links = StreamController<Uri>();
    final opened = <Uri>[];
    await open(tester, await session(log), links: links.stream, opened: opened);
    expect(find.text('네이버로 확인'), findsNothing, reason: '연동하지 않은 SNS');
    expect(canSave(tester), isFalse, reason: '본인 확인 전');

    await tester.tap(find.text('카카오로 확인'));
    await tester.pump();
    expect(opened.single.path, '/app/social/kakao');
    // 연동하지 않은 카카오 계정으로 로그인하고 오면 확인되지 않습니다.
    links.add(Uri.parse('javaboard://auth?signup=stranger'));
    await tester.pumpAndSettle();
    expect(find.text('이 계정에 연동된 SNS로 다시 로그인하세요.'), findsOneWidget);
    expect(log, isEmpty);

    await tester.tap(find.text('카카오로 확인'));
    await tester.pump();
    links.add(Uri.parse('javaboard://auth?code=xyz'));
    await tester.pumpAndSettle();
    expect(log.single, startsWith('POST /api/v1/me/reauth/sns {"code":"xyz"'));

    await tester.enterText(find.byType(TextField).first, 'newname');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(log.last,
        'PUT /api/v1/me/username {"username":"newname","reauthTicket":"ticket"}');
    unawaited(links.close());
  });

  testWidgets('이메일 코드로 확인하고, 겹치는 아이디면 다시 확인하지 않고 바꿔 본다', (tester) async {
    final log = <String>[];
    var refusal = json({
      'detail': '이미 사용 중인 아이디입니다.',
      'errors': {
        'username': ['이미 사용 중인 아이디입니다.']
      }
    }, 409);
    await open(tester, await session(log, change: (_) => refusal));
    await tester.tap(find.text('이메일로 확인 코드 보내기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, 'ABCD1234');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
    expect(log, [
      'POST /api/v1/me/reauth/email',
      'POST /api/v1/me/reauth/email/confirm {"code":"ABCD1234"}',
    ]);

    await tester.enterText(find.byType(TextField).first, 'taken');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('이미 사용 중인 아이디입니다.'), findsOneWidget);
    expect(canSave(tester), isTrue);

    // 확인한 지 오래됐으면 다시 확인하게 합니다.
    refusal = json({'detail': '본인 확인이 필요합니다.'}, 400);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('카카오로 확인'), findsOneWidget);
    expect(canSave(tester), isFalse);
  });

  testWidgets('확인할 방법이 없으면 관리자에게 문의하라고 안내한다', (tester) async {
    await open(tester, await session([], providers: const [], email: false));
    expect(find.textContaining('관리자에게 문의하세요'), findsOneWidget);
    expect(canSave(tester), isFalse);
  });
}
