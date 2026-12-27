import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';
import 'package:javaboard_app/screens/social_link_screen.dart';

import '../support/fake_server.dart';

/// SNS로 로그인하고 가입하기: 브라우저에서는 동의만 하고, 나머지는 앱 화면에서.
void main() {
  const signIn = 'POST /api/v1/auth/social/';
  final signedIn = {
    'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
    'member': {'nickname': '새회원'},
  };
  const newcomer = {
    'provider': '카카오',
    'nickname': '카카오이름',
    'email': 'me@kakao.com',
    'account': null,
  };

  late FakeBrowser browser;
  late Session session;

  /// 서버에 보낸 SNS 로그인·가입 요청("주소의 끝", 본문).
  late List<(String, Map)> sent;
  setUp(() {
    browser = FakeBrowser();
    sent = [];
  });

  /// 로그인 화면을 폰 크기로 엽니다. 로그인되면 닫히고 "첫 화면"이 보입니다. [answers]는 SNS 로그인
  /// 주소의 끝마다 서버의 답.
  Future<void> openLogin(
      WidgetTester tester, Map<String, http.Response> answers) async {
    phone(tester);
    session = await sessionWith({
      for (final path in answers.keys)
        '$signIn$path': (http.Request req) {
          sent.add((path, jsonDecode(req.body) as Map));
          return answers[path];
        }
    }, login: false);
    await show(tester, const Scaffold(body: Text('첫 화면')));
    tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(
        builder: (_) => LoginScreen(
            session: session,
            links: browser.links,
            openBrowser: browser.open)));
    await tester.pumpAndSettle();
  }

  void expectSignedIn() {
    expect(session.signedIn, isTrue);
    expect(find.text('첫 화면'), findsOneWidget);
  }

  /// 전체 동의하고 "가입하기"를 누릅니다.
  Future<void> join(WidgetTester tester) async {
    await tester.ensureVisible(find.textContaining('전체 동의'));
    await tester.tap(find.textContaining('전체 동의'));
    await tester.pump();
    await tester.ensureVisible(find.text('가입하기'));
    await tester.pump();
    await tester.tap(find.text('가입하기'));
    await tester.pumpAndSettle();
  }

  testWidgets('SNS 아이콘은 글씨 없이 한 줄로 맨 위에 있고, 낭독기는 이름을 읽는다', (tester) async {
    final names = ['네이버', '카카오', '구글', '애플'];
    void inOneRow(String action) {
      final icons = [
        for (final name in names) find.byTooltip('$name로 $action'),
      ];
      expect(
          {for (final icon in icons) tester.getCenter(icon).dy}, hasLength(1));
      expect(tester.getCenter(icons.first).dy,
          lessThan(tester.getCenter(find.widgetWithText(TextField, '아이디')).dy));
      expect(find.textContaining('SNS'), findsNothing);
      expect(find.text('네이버로 $action'), findsNothing);
      expect(tester.getSemantics(icons.first),
          isSemantics(tooltip: '네이버로 $action', isButton: true));
    }

    final handle = tester.ensureSemantics();
    await openLogin(tester, {});
    inOneRow('로그인');
    await tester.tap(find.text('회원가입'));
    await tester.pumpAndSettle();
    inOneRow('가입');
    handle.dispose();
  });

  testWidgets('이미 회원이면 브라우저에서 돌아오자마자 로그인된다', (tester) async {
    await openLogin(tester, {'exchange': json(signedIn)});
    expect(find.text('아이디 찾기'), findsOneWidget);
    expect(find.text('비밀번호 찾기'), findsOneWidget);
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    final opened = browser.opened.single;
    expect(opened.path, '/app/social/kakao');
    final challenge = opened.queryParameters['challenge']!;
    expect(challenge, hasLength(43));

    await browser.back(tester, 'code=xyz');
    expect(sent.single.$1, 'exchange');
    expect(sent.single.$2['code'], 'xyz');
    expect(sent.single.$2['verifier'], isNot(challenge));
    expectSignedIn();
  });

  for (final from in ['로그인', '회원가입']) {
    testWidgets('$from에서 처음 온 SNS 계정: 앱의 가입 화면이 채워져 있고 동의만 하면 가입된다',
        (tester) async {
      await openLogin(
          tester, {'signup': json(newcomer), 'register': json(signedIn, 201)});
      if (from == '회원가입') {
        await tester.tap(find.text('회원가입'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byTooltip(from == '로그인' ? '카카오로 로그인' : '카카오로 가입'));
      await tester.pump();
      await browser.back(tester, 'signup=ticket');

      expect(find.text('카카오 계정으로 가입합니다.', findRichText: true), findsOneWidget);
      expect(find.widgetWithText(TextField, '카카오이름'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'me@kakao.com'), findsOneWidget);
      expect(find.byType(TextField), findsNWidgets(2),
          reason: '아이디와 비밀번호는 묻지 않음');
      await join(tester);

      final [(_, asked), (path, form)] = sent;
      expect(path, 'register');
      expect(form['ticket'], 'ticket');
      expect(form['verifier'], asked['verifier']);
      expect(form['nickname'], '카카오이름');
      expect(form['email'], 'me@kakao.com');
      expect(form['over14'], isTrue);
      expect(form['agreeTerms'], isTrue);
      expectSignedIn();
    });
  }

  testWidgets('가입하다 뒤로 가면 로그인 화면으로 돌아와 다시 누를 수 있다', (tester) async {
    await openLogin(tester, {'signup': json(newcomer)});
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    await browser.back(tester, 'signup=ticket');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(session.signedIn, isFalse);
    await tester.tap(find.byTooltip('네이버로 로그인'));
    await tester.pump();
    expect(browser.opened.last.path, '/app/social/naver');
  });

  testWidgets('같은 이메일로 가입한 계정이 있으면 비밀번호를 확인해 연동하고 로그인한다', (tester) async {
    final answers = {
      'signup': json({
        ...newcomer,
        'account': {'username': 'te******', 'refusal': null}
      }),
      'link': json({
        'errors': {
          'password': ['비밀번호가 올바르지 않습니다.']
        }
      }, 400),
    };
    await openLogin(tester, answers);
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    await browser.back(tester, 'signup=ticket');
    expect(find.byType(SocialLinkScreen), findsOneWidget);
    expect(
        find.text('카카오 계정의 이메일로 이미 가입한 계정(te******)이 있습니다.',
            findRichText: true),
        findsOneWidget);

    final password = find.widgetWithText(TextField, '비밀번호');
    await tester.enterText(password, 'wrong');
    await tester.tap(find.text('연동하고 로그인'));
    await tester.pumpAndSettle();
    expect(
        find.descendant(of: password, matching: find.text('비밀번호가 올바르지 않습니다.')),
        findsOneWidget);

    answers['link'] = json(signedIn);
    await tester.enterText(password, 'right');
    await tester.tap(find.text('연동하고 로그인'));
    await tester.pumpAndSettle();
    expect(sent.last.$2, {
      'ticket': 'ticket',
      'verifier': sent.first.$2['verifier'],
      'password': 'right',
      'deviceName': 'Android',
    });
    expectSignedIn();
  });

  testWidgets('비밀번호가 없는 계정이면 이유를 알리고, 다른 이메일로 새로 가입할 수 있다', (tester) async {
    const refusal = '이 계정은 비밀번호가 없습니다. 연동된 SNS로 로그인한 뒤 내 정보에서 연동하세요.';
    await openLogin(tester, {
      'signup': json({
        ...newcomer,
        'email': null,
        'account': {'username': null, 'refusal': refusal}
      }),
      'register': json(signedIn, 201),
    });
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    await browser.back(tester, 'signup=ticket');
    expect(find.text(refusal), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('연동하고 로그인'), findsNothing);

    await tester.tap(find.text('다른 이메일로 새로 가입'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '이메일'), 'new@a.com');
    await join(tester);
    expect(sent.last.$2['email'], 'new@a.com');
    expectSignedIn();
  });

  testWidgets('SNS 로그인을 마치지 못하면 아이콘 바로 밑에 이유가 보이고, 다시 누르면 없어진다',
      (tester) async {
    await openLogin(tester, {
      'signup': json({'detail': 'SNS 로그인이 만료되었습니다. 다시 시도해 주세요.'}, 401),
    });
    for (final (result, reason) in [
      ('error=social', 'SNS 로그인을 마치지 못했습니다. 다시 시도해 주세요.'),
      (
        'error=social-unavailable',
        '이 SNS 계정으로는 로그인할 수 없습니다. 탈퇴했거나 이용이 제한된 계정, 또는 관리자 계정입니다.'
      ),
      ('signup=old', 'SNS 로그인이 만료되었습니다. 다시 시도해 주세요.'),
    ]) {
      await tester.tap(find.byTooltip('카카오로 로그인'));
      await tester.pump();
      expect(find.text(reason), findsNothing);
      await browser.back(tester, result);
      expect(
          tester.getCenter(find.text(reason)).dy,
          inExclusiveRange(tester.getCenter(find.byTooltip('카카오로 로그인')).dy,
              tester.getCenter(find.text('또는')).dy));
    }
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pump();
    expect(find.textContaining('만료되었습니다'), findsNothing);
  });

  testWidgets('브라우저를 열지 못하면 알리고, SNS를 켜지 않은 사이트에는 아이콘도 "또는"도 없다',
      (tester) async {
    phone(tester);
    await show(
        tester,
        LoginScreen(
            session: await FakeServer().session(login: false),
            links: browser.links,
            openBrowser: (_) async => false));
    await tester.tap(find.byTooltip('카카오로 로그인'));
    await tester.pumpAndSettle();
    expect(find.text('브라우저를 열지 못했습니다.'), findsOneWidget);

    final plain = await sessionWith({'GET /api/v1/app': <String, Object?>{}},
        login: false);
    for (final screen in [
      LoginScreen(key: UniqueKey(), session: plain),
      RegisterScreen(key: UniqueKey(), session: plain),
    ]) {
      await show(tester, screen);
      expect(find.text('또는'), findsNothing);
      expect(find.text('아이디로 가입'), findsNothing);
    }
  });
}
