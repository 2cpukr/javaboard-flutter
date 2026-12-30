import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import '../support/fake_server.dart';
import '../support/one_phone.dart';

/// 기기에 둔 첫 화면 글은 그 로그인으로만 보이고, 로그인이 바뀌거나 끊기면 지워집니다.
void main() {
  /// 회원으로 앱을 열어 첫 화면이 기기에 남은 폰.
  Future<OnePhone> kept(WidgetTester tester) async {
    final phone = OnePhone(tester);
    await phone.logIn();
    return phone;
  }

  testWidgets('로그아웃하면 바로 지우고, 다시 켜도 회원이 보던 글이 나오지 않는다', (tester) async {
    final phone = await kept(tester);
    final session = await phone.open(FakeServer(title: '회원 글'));
    expect(phone.mine, unorderedEquals(['home', 'myBoards']));
    await phone.close();
    await session.logout();
    expect(phone.mine, isEmpty);

    await phone.open(FakeServer(title: '새 글')..wait = _never, settle: false);
    expect(find.textContaining('회원 글'), findsNothing);
    await tester.pump(const Duration(seconds: 45));
  });

  testWidgets('앱이 꺼진 동안 다른 기기에서 로그아웃됐으면, 켤 때 지우고 방문자의 글로 바꾼다', (tester) async {
    final phone = await kept(tester);
    await phone.open(FakeServer(title: '회원 글'));
    await phone.open(FakeServer(title: '방문자 글'), settle: false,
        answer: (req) async {
      await Future<void>.delayed(const Duration(milliseconds: 50));
      return req.url.path == '/api/v1/auth/refresh' ||
              req.headers.containsKey('Authorization')
          ? json(null, 401)
          : null;
    });
    // 아직 끊긴 줄 모르는 동안에는 지난번 글입니다.
    expect(findTitle('회원 글 1'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.textContaining('회원 글'), findsNothing);
    expect(findTitle('방문자 글 1'), findsOneWidget);
    expect(find.byTooltip('스크랩'), findsNothing);
    expect(phone.mine, isEmpty);

    // 방문자로 받은 것은 다음에 켤 때 다시 씁니다.
    await phone.open(FakeServer(title: '방문자 글'));
    expect(phone.mine, ['home']);
  });

  testWidgets('끊긴 로그인이고 방문자는 글을 볼 수 없으면, 회원이 보던 글을 남기지 않는다', (tester) async {
    final phone = await kept(tester);
    await phone.open(FakeServer(title: '회원 글'));
    await phone.open(FakeServer(),
        answer: (req) => req.url.path == '/api/v1/auth/refresh' ||
                req.url.path == '/api/v1/home' ||
                req.headers.containsKey('Authorization')
            ? json(null, 401)
            : null);
    expect(find.textContaining('회원 글'), findsNothing);
    expect(phone.mine, isEmpty);
  });

  testWidgets('다른 회원으로 로그인하면 앞 회원의 글은 지워지고 새 회원의 글로 바뀐다', (tester) async {
    final phone = await kept(tester);
    final session = await phone.open(FakeServer(title: '회원 글'));
    await phone.close();
    await session.login('other', 'pw');
    expect(phone.mine, isEmpty);
  });

  testWidgets('묻는 사이에 로그아웃하면 늦게 온 회원의 글을 기기에 두지 않는다', (tester) async {
    final phone = await kept(tester);
    final late = Completer<void>();
    final session = await phone.open(
        FakeServer(title: '회원 글')
          ..wait = (req) =>
              req.url.path == '/api/v1/home' ? late.future : Future.value(),
        settle: false);
    await phone.close();
    await session.logout();
    late.complete();
    await tester.pump();
    await tester.pump();
    expect(phone.mine, isEmpty);
  });

  testWidgets('토큰만 지워졌거나 지우기 전에 앱이 꺼졌으면, 켤 때 보이지 않고 지운다', (tester) async {
    final phone = await kept(tester);
    await phone.open(FakeServer(title: '회원 글'));
    await phone.close();
    await phone.tokens.clear();
    await phone.open(FakeServer()..wait = _never, settle: false);
    expect(find.textContaining('회원 글'), findsNothing);
    expect(phone.mine, isEmpty);
    await tester.pump(const Duration(seconds: 45));
  });
}

Future<void> _never(Object _) => Completer<void>().future;
