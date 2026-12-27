import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:javaboard_app/auth/login_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/read_posts.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';
import '../support/main_screens.dart';

void main() {
  setUpAll(loadPhoneFont);

  testWidgets('30자 닉네임은 한 줄로 줄여 넘치지 않는다', (tester) async {
    const long = '가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나';
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: SizedBox(
          width: 120,
          child: Row(children: [
            Flexible(
                child: MemberName(const Author(name: long),
                    api: ApiClient(baseUrl: 'http://server'), signedIn: true)),
          ]),
        ),
      ),
    ));
    final text = tester.widget<Text>(find.text(long));
    expect(text.maxLines, 1);
    expect(text.overflow, TextOverflow.ellipsis);
    expect(tester.takeException(), isNull);
  });

  testWidgets('뒤로, 복사 같은 Flutter의 기본 글자도 한국어로 나온다', (tester) async {
    final session = await FakeServer().session();
    await tester.pumpWidget(JavaboardApp(session: session));
    await tester.pumpAndSettle();
    final words =
        MaterialLocalizations.of(tester.element(find.byType(NavigationBar)));
    expect(words.backButtonTooltip, '뒤로');
    expect(words.copyButtonLabel, '복사');
    expect(words.pasteButtonLabel, '붙여넣기');
  });

  testWidgets('비밀번호 눈 아이콘: 관리자 설정을 따르고, 값이 없으면 보임', (tester) async {
    for (final (info, shown) in [
      (<String, dynamic>{}, true),
      (<String, dynamic>{'passwordReveal': true}, true),
      (<String, dynamic>{'passwordReveal': false}, false),
    ]) {
      final session = Session(ApiClient(
          baseUrl: 'http://server',
          client: MockClient((_) async => json(info))));
      await session.loadAppInfo();
      await tester.pumpWidget(
          MaterialApp(home: LoginScreen(key: UniqueKey(), session: session)));
      expect(find.byTooltip('비밀번호 보기'), shown ? findsOneWidget : findsNothing);
      if (shown) {
        await tester.tap(find.byTooltip('비밀번호 보기'));
        await tester.pump();
        final field = tester.widget<TextField>(find.byType(TextField).last);
        expect(field.obscureText, isFalse);
        expect(find.byTooltip('비밀번호 숨기기'), findsOneWidget);
      }
    }
  });

  for (final MapEntry(key: name, value: screen) in mainScreens.entries) {
    testWidgets('$name: 폰에서 글자를 1.3배로 키워도 넘치지 않는다', (tester) async {
      phone(tester, size: const Size(360, 640), textScale: 1.3);
      final session = await FakeServer(title: '아주 긴 제목 ' * 10).session();
      await show(tester, screen(session));
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 작은 폰에서 글자를 두 배로 키워도 넘치지 않는다', (tester) async {
      phone(tester, size: const Size(320, 568), textScale: 2);
      final session = await FakeServer(title: '아주 긴 제목 ' * 10).session();
      await show(tester, screen(session));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('쪽지함: 고르는 중에도 작은 폰의 큰 글자에서 넘치지 않는다', (tester) async {
    phone(tester, size: const Size(320, 568), textScale: 2);
    final session = await FakeServer(title: '아주 긴 제목 ' * 10).session();
    await show(tester, mainScreens['쪽지함']!(session));
    await tester.tap(find.byTooltip('여러 개 고르기'));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('글 목록: 새 댓글 수가 붙어도 작은 폰의 큰 글자에서 넘치지 않는다', (tester) async {
    phone(tester, size: const Size(320, 568), textScale: 2);
    ReadPosts.store = MemoryReadPostStore(
        {for (var i = 1; i <= 20; i++) i: (comments: 1, last: 1)});
    addTearDown(() => ReadPosts.store = MemoryReadPostStore());
    final session = await FakeServer(title: '아주 긴 제목 ' * 10).session();
    await show(tester, mainScreens['글 목록']!(session));
    expect(find.text('+11'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('댓글의 이름 줄: 연월일까지 든 시각은 이름 옆에, 자리가 모자라면 아랫줄에 다 보인다',
      (tester) async {
    phone(tester, size: const Size(320, 900), textScale: 1);
    Map<String, Object?> comment(int id, String author) => {
          'id': id,
          'author': author,
          'authorKey': 'key$id',
          'writtenAt': '2026-12-26 10:0$id',
          'content': '댓글 $id',
          'canReply': true,
          'edited': true,
        };
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': {
        'article': {
          'id': 7,
          'title': '글',
          'author': '글쓴이',
          'writtenAt': '2026-12-26 09:00',
          'content': '본문',
        },
        'permissions': {'comment': true},
        'comments': {
          'items': [comment(1, '영희'), comment(2, FakeServer.longNickname)],
          'count': 2,
          'pages': {'current': 1, 'total': 1},
        },
      },
    });
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    final short = tester.getRect(find.textContaining('2026-12-26 10:01'));
    final name = tester.getRect(find.text('영희'));
    expect(short.left, greaterThan(name.right));
    expect(short.center.dy, closeTo(name.center.dy, 4));
    final long = tester.getRect(find.textContaining('2026-12-26 10:02'));
    expect(
        long.top,
        greaterThanOrEqualTo(
            tester.getRect(find.text(FakeServer.longNickname)).bottom));
  });
}
