import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/auth/login_screen.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

/// 비회원이 막히는 곳: 로그인해야 되는 것을 그 자리에서 알리고, 로그인하면 하던 곳에서 이어집니다.
void main() {
  const post = 'GET /api/v1/boards/free/articles/7';
  const help = '회원이라면 로그인한 뒤 볼 수 있어요.';
  final comment = find.text('댓글을 쓰려면 로그인하세요.');

  bool visitor(http.Request req) => !req.headers.containsKey('Authorization');

  http.Response refused(http.Request req) =>
      json({'detail': '이 게시판의 글을 볼 권한이 없습니다.'}, 403);

  Map<String, Object?> article({Map<String, Object?>? comments}) => {
        'article': {'id': 7, 'title': '회원 글', 'content': '회원만 보는 본문'},
        'permissions': {'comment': true},
        'comments': comments ??
            {
              'items': const <Object>[],
              'count': 0,
              'pages': {'current': 1, 'total': 1}
            },
      };

  Widget open(Session session, {String board = '', bool fromList = false}) =>
      ArticleScreen(
          session: session,
          boardCode: 'free',
          boardName: board,
          fromList: fromList,
          articleId: 7);

  Future<void> logIn(WidgetTester tester) async {
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '아이디'), 'me');
    await tester.enterText(find.widgetWithText(TextField, '비밀번호'), 'pw');
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pumpAndSettle();
  }

  testWidgets('회원만 보는 글: 로그인 버튼으로 로그인하면 그 글이 열린다', (tester) async {
    final session = await sessionWith(
        {post: (http.Request req) => visitor(req) ? refused(req) : article()},
        login: false);
    await show(tester, open(session));
    expect(find.text('이 게시판의 글을 볼 권한이 없습니다.'), findsOneWidget);
    expect(find.text(help), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await logIn(tester);
    expect(find.text('회원만 보는 본문'), findsOneWidget);
    expect(find.text(help), findsNothing);
    expect(find.byType(CommentBox), findsOneWidget);
  });

  testWidgets('게시판 탭의 회원순위는 방문자에게도 보이고, 누르면 로그인 화면이 열린다', (tester) async {
    phone(tester);
    await show(tester,
        HomeShell(session: await sessionWith({}, login: false), initialTab: 1));
    await tester.tap(find.byTooltip('회원순위'));
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
  });

  testWidgets('로그인하지 않고 돌아오면 이유가 그대로 있다', (tester) async {
    final session = await sessionWith({post: refused}, login: false);
    await show(tester, open(session));
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text(help), findsOneWidget);
  });

  testWidgets('로그인해도 안 되는 것에는 로그인 버튼이 없다', (tester) async {
    for (final (login, answer) in [
      (false, json({'detail': '글을 찾을 수 없습니다.'}, 404)),
      (false, json({'detail': '점검 중입니다.'}, 503)),
      (true, json({'detail': '비밀글입니다.'}, 403)),
    ]) {
      final session = await sessionWith({post: answer}, login: login);
      await show(tester, KeyedSubtree(key: UniqueKey(), child: open(session)));
      expect(find.byType(FilledButton), findsNothing);
      expect(find.text(help), findsNothing);
    }
  });

  testWidgets('회원만 보는 게시판의 글 목록에도 로그인 버튼이 있다', (tester) async {
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles': (http.Request req) => visitor(req)
          ? refused(req)
          : {
              'rows': [
                {'id': 7, 'title': '회원 글'}
              ],
              'page': 1,
              'totalPages': 1
            }
    }, login: false);
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '회원 게시판')));
    await tester.tap(find.widgetWithText(FilledButton, '로그인'));
    await logIn(tester);
    expect(find.text('회원 글'), findsOneWidget);
    expect(find.byTooltip('글쓰기'), findsOneWidget);
  });

  Map<String, Object?> board(bool visitor, {bool offered = true}) => {
        'board': {'name': '자유게시판'},
        'postForm': true,
        'permissions': {'write': !visitor},
        'signInToWrite': visitor && offered,
      };

  testWidgets('비회원의 글 목록: 글쓰기를 누르고 로그인하면 바로 글쓰기 화면이 열린다', (tester) async {
    phone(tester);
    final session = await sessionWith(
        {'GET /api/v1/boards/free': (http.Request req) => board(visitor(req))},
        login: false);
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    await tester.tap(find.byTooltip('글쓰기'));
    await logIn(tester);
    expect(find.byType(ArticleWriteScreen), findsOneWidget);
  });

  testWidgets('비회원이 글쓰기를 눌렀다가 로그인하지 않으면 목록 그대로다', (tester) async {
    phone(tester);
    final session = await sessionWith(
        {'GET /api/v1/boards/free': (http.Request req) => board(visitor(req))},
        login: false);
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    await tester.tap(find.byTooltip('글쓰기'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListScreen), findsOneWidget);
    expect(find.byType(ArticleWriteScreen), findsNothing);
  });

  testWidgets('회원도 못 쓰는 게시판의 목록에는 비회원에게 글쓰기가 없다', (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/boards/free': (http.Request req) =>
          board(visitor(req), offered: false)
    }, login: false);
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    expect(find.byTooltip('글쓰기'), findsNothing);
  });

  testWidgets('댓글 아래: 비회원에게만 로그인 안내, 로그인하면 댓글 칸이 나온다', (tester) async {
    phone(tester, size: const Size(390, 2000));
    final session = await FakeServer().session(login: false);
    await show(tester, open(session));
    expect(find.byType(CommentBox), findsNothing);
    await tester.tap(comment);
    await logIn(tester);
    expect(comment, findsNothing);
    expect(find.byType(CommentBox), findsOneWidget);
  });

  testWidgets('회원에게만 보이는 댓글: 몇 개인지 알리고, 로그인하면 보인다', (tester) async {
    phone(tester, size: const Size(390, 2000));
    final session = await sessionWith({
      post: (http.Request req) => article(comments: {
            'items': [
              if (!visitor(req))
                {'id': 1, 'author': '회원', 'content': '회원만 보는 댓글'}
            ],
            'count': 1,
            'pages': {'current': 1, 'total': 1},
            'membersOnly': visitor(req),
          })
    }, login: false);
    await show(tester, open(session));
    expect(comment, findsNothing);
    await tester.tap(find.text('로그인하면 댓글 1개를 볼 수 있습니다.'));
    await logIn(tester);
    expect(find.text('회원만 보는 댓글'), findsOneWidget);
  });

  testWidgets('글 위의 게시판 이름: 목록에서 온 글은 그 목록으로 돌아가고, 다른 곳에서 온 글은 목록을 연다',
      (tester) async {
    final asked = <String>[];
    final session = await sessionWith({}, asked: asked, login: false);
    Future<void> openFrom(Widget post) async {
      await show(
          tester,
          Scaffold(
              key: UniqueKey(),
              body: Builder(
                  builder: (context) => TextButton(
                      onPressed: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => post)),
                      child: const Text('여는 곳')))));
      await tester.tap(find.text('여는 곳'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(
          of: find.byType(AppBar), matching: find.text('자유게시판')));
      await tester.pumpAndSettle();
    }

    await openFrom(open(session, board: '자유게시판', fromList: true));
    expect(find.text('여는 곳'), findsOneWidget);

    // 이름을 모르고 연 글(알림, 푸시)은 게시판 정보에서 읽습니다.
    asked.clear();
    await openFrom(open(session));
    expect(find.byType(ArticleListScreen), findsOneWidget);
    expect(asked, contains('/api/v1/boards/free/articles?page=1'));
  });
}
