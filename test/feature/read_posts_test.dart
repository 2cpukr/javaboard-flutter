import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/read_mark.dart';
import 'package:javaboard_app/board/read_posts.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

Map<String, Object?> _comment(int id, {bool mine = false}) => {
      'id': id,
      'author': '회원$id',
      'writtenAt': '12-25 10:00',
      'content': '댓글 $id',
      'mine': mine,
    };

/// 글 7의 댓글을 [comments]로 답하는 서버 값(목록에는 [listed]개).
Map<String, Object?> _server(List<Map<String, Object?>> comments,
        {int? listed, int? count, int pages = 1}) =>
    {
      'GET /api/v1/boards/free/articles': {
        'rows': [
          {'id': 7, 'title': '일곱째 글', 'comments': listed ?? comments.length},
          {'id': 8, 'title': '여덟째 글', 'comments': 4},
        ],
        'page': 1,
        'totalPages': 1,
      },
      'GET /api/v1/boards/free/articles/7': {
        'article': {'id': 7, 'title': '일곱째 글', 'content': '본문'},
        'comments': {
          'items': comments,
          'count': count ?? comments.length,
          'pages': {'current': 1, 'total': pages},
        },
      },
    };

Color? _titleColor(WidgetTester tester, String title) {
  final text = tester.widget<Text>(findTitle(title));
  return text.style?.color ?? text.textSpan?.style?.color;
}

void main() {
  setUp(() => ReadPosts.store = MemoryReadPostStore());
  tearDown(() => ReadPosts.store = MemoryReadPostStore());

  Widget list(Session session) => ArticleListScreen(
      session: session, board: const BoardItem('free', '자유게시판'));
  Widget post(Session session) =>
      ArticleScreen(session: session, boardCode: 'free', articleId: 7);

  testWidgets('글을 읽고 돌아오면 그 글의 제목만 흐려진다', (tester) async {
    final session = await sessionWith(_server([_comment(1)]));
    await show(tester, list(session));
    final fresh = _titleColor(tester, '일곱째 글');
    await tester.tap(findTitle('일곱째 글'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(_titleColor(tester, '일곱째 글'), isNot(fresh));
    expect(_titleColor(tester, '여덟째 글'), fresh);
    expect(find.textContaining('+'), findsNothing);
  });

  testWidgets('읽은 뒤 댓글이 늘면 +수, 안 읽은 글과 댓글이 준 글에는 없다', (tester) async {
    for (final (listed, mark) in [(6, '+3'), (3, null), (2, null)]) {
      ReadPosts.store = MemoryReadPostStore({7: (comments: 3, last: 3)});
      final session = await sessionWith(_server([], listed: listed));
      await show(tester, KeyedSubtree(key: UniqueKey(), child: list(session)));
      expect(find.textContaining('+'),
          mark == null ? findsNothing : findsOneWidget);
      if (mark != null) expect(find.text(mark), findsOneWidget);
    }
  });

  testWidgets('다시 연 글은 새 댓글에만 N, 내 댓글에는 없고, 당겨서 새로 고치면 없어진다', (tester) async {
    ReadPosts.store = MemoryReadPostStore({7: (comments: 2, last: 2)});
    final session = await sessionWith(_server([
      _comment(1),
      _comment(2),
      _comment(3),
      _comment(4, mine: true),
    ]));
    await show(tester, post(session));
    expect(find.text('N'), findsOneWidget);
    // 이름과 시각보다 튀지 않게: 배경 없는 작은 글자.
    expect(
        find.descendant(
            of: find.byType(NewMark), matching: find.byType(DecoratedBox)),
        findsNothing);
    expect(tester.widget<Text>(find.text('N')).style!.fontSize, lessThan(10));
    expect(session.reads[7], (comments: 4, last: 4));
    // 댓글 수 옆에도 몇 개인지 있고, 내 댓글은 세지 않습니다.
    expect(find.text('새 댓글 1'), findsOneWidget);

    await tester.fling(find.text('본문'), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(find.text('N'), findsNothing);
    expect(find.textContaining('새 댓글'), findsNothing);
  });

  testWidgets('처음 여는 글의 댓글에는 N이 없다', (tester) async {
    final session = await sessionWith(_server([_comment(1), _comment(2)]));
    await show(tester, post(session));
    expect(find.text('N'), findsNothing);
    expect(session.reads[7], (comments: 2, last: 2));
  });

  testWidgets('댓글이 없을 때 읽은 글은 첫 댓글부터 N', (tester) async {
    final before = await sessionWith(_server([]));
    await show(tester, post(before));
    expect(before.reads[7], (comments: 0, last: 0));

    final session = await sessionWith(_server([_comment(5)]));
    await show(tester, KeyedSubtree(key: UniqueKey(), child: post(session)));
    expect(find.text('N'), findsOneWidget);
  });

  testWidgets('회원에게만 보이는 댓글은 수만 기억한다', (tester) async {
    final session = await sessionWith(_server([], count: 5));
    await show(tester, post(session));
    expect(session.reads[7], (comments: 5, last: null));
  });

  testWidgets('더 불러온 댓글도 본 것이 된다', (tester) async {
    final session = await sessionWith({
      ..._server([_comment(1)], count: 2, pages: 2),
      'GET /api/v1/boards/free/articles/7/comments': {
        'items': [_comment(9)],
        'count': 2,
        'pages': {'current': 2, 'total': 2},
      },
    });
    await show(tester, post(session));
    if (find.text('댓글 더 보기').evaluate().isNotEmpty) {
      await tester.tap(find.text('댓글 더 보기'));
      await tester.pumpAndSettle();
    }
    expect(session.reads[7], (comments: 2, last: 9));
  });

  testWidgets('읽은 글은 서버에 알리지 않는다', (tester) async {
    final sent = <String>[];
    final session = await sessionWith(_server([_comment(1)]), sent: sent);
    await show(tester, post(session));
    expect(sent, isEmpty);
  });
}
