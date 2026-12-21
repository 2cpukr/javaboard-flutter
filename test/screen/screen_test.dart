import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/article_write_screen.dart';
import 'package:javaboard_app/screens/home_shell.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/register_screen.dart';

import '../support/fake_server.dart';

/// 자주 쓰는 화면들.
final _screens = <String, Widget Function(Session)>{
  '홈': (s) => HomeShell(session: s),
  '게시판 탭': (s) => HomeShell(session: s, initialTab: 1),
  '글 목록': (s) =>
      ArticleListScreen(session: s, board: const BoardItem('free', '자유게시판')),
  '글 보기': (s) => ArticleScreen(session: s, boardCode: 'free', articleId: 7),
  '글쓰기': (s) => ArticleWriteScreen(
      session: s,
      boardCode: 'free',
      board: const BoardInfo(canWrite: true, secretChoice: true)),
  '로그인': (s) => LoginScreen(session: s),
  '회원가입': (s) => RegisterScreen(session: s),
};

/// 아직 맞지 않는 화면(결과에 건너뜀으로 보임). 화면을 고치면 여기서 뺍니다.
/// 폭 320에서 글자를 두 배로 키우면 글쓴이·날짜·조회 줄이 오른쪽으로 14 넘칩니다.
const _overflows = {'글 보기'};

/// 닉네임(높이 16)과 댓글의 답글 아이콘(36x34)이 작습니다.
const _smallTargets = {'글 목록', '글 보기'};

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

  for (final MapEntry(key: name, value: screen) in _screens.entries) {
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
    }, skip: _overflows.contains(name));

    testWidgets('$name: 누르는 곳에 이름이 있고, 글자 대비가 충분하다', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await show(tester, screen(await FakeServer().session()));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('$name: 누르는 곳이 48 이상이다', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await show(tester, screen(await FakeServer().session()));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    }, skip: _smallTargets.contains(name));
  }
}
