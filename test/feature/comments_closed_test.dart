import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';

import '../support/fake_server.dart';

/// 글마다 댓글 닫기: 글쓴이가 닫고 열며, 닫힌 동안에는 아무도 쓰거나 고치지 못합니다.
void main() {
  const board = {
    'board': {'listScope': 'ALL'},
    'permissions': {'write': true, 'comment': true},
    'postForm': true,
  };
  const why = '다른 회원의 댓글이 10개 이상일 때 닫을 수 있습니다. 지금은 1개입니다.';

  Map<String, dynamic> article(
          {String? closed,
          bool mine = true,
          bool may = true,
          bool few = false}) =>
      {
        'article': {
          'id': 7,
          'title': '다툼이 난 글',
          'content': '본문',
          'mine': mine,
          'commentsClosed': closed,
          'canCloseComments': may,
        },
        'permissions': {'comment': closed == null},
        'own': {if (few) 'closeRefusal': why},
        'comments': {
          'items': [
            {
              'id': 1,
              'author': '나',
              'text': '내 댓글',
              'mine': true,
              'canReply': true
            }
          ],
          'count': 1,
          'page': 1,
          'totalPages': 1,
        },
      };

  Future<List<String>> open(WidgetTester tester, Object? Function() answer,
      {bool login = true, Map<String, Object?> more = const {}}) async {
    phone(tester);
    final sent = <String>[];
    final session = await sessionWith({
      'GET /api/v1/boards/free': board,
      'GET /api/v1/boards/free/articles/7': (_) => answer(),
      ...more,
    }, sent: sent, login: login);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.pumpAndSettle();
    return sent;
  }

  Future<void> menu(WidgetTester tester, String item) async {
    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(item));
    await tester.pumpAndSettle();
  }

  testWidgets('글쓴이가 물음에 답하면 닫히고, 다시 열 수 있다', (tester) async {
    String? closed;
    final sent = await open(tester, () => article(closed: closed), more: {
      'PUT /api/v1/boards/free/articles/7/comments-closed': (_) {
        closed = 'AUTHOR';
        return {'closed': true};
      },
      'DELETE /api/v1/boards/free/articles/7/comments-closed': (_) {
        closed = null;
        return {'closed': false};
      },
    });
    expect(find.byType(CommentBox), findsOneWidget);
    await menu(tester, '댓글 닫기');
    expect(find.textContaining('아무도 댓글과 답글을'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    await menu(tester, '댓글 닫기');
    await tester.tap(find.widgetWithText(FilledButton, '댓글 닫기'));
    await tester.pumpAndSettle();
    expect(sent.single,
        startsWith('PUT /api/v1/boards/free/articles/7/comments-closed'));
    expect(find.text('글쓴이가 댓글을 닫았습니다.'), findsOneWidget);
    expect(find.byType(CommentBox), findsNothing);
    expect(find.byTooltip('답글'), findsNothing);

    await menu(tester, '댓글 열기');
    expect(sent.last, startsWith('DELETE '));
    expect(find.text('글쓴이가 댓글을 닫았습니다.'), findsNothing);
    expect(find.byType(CommentBox), findsOneWidget);
  });

  testWidgets('다른 회원의 댓글이 모자라면 까닭만 알리고, 그 사이 다 찼으면 묻는다', (tester) async {
    var few = true;
    final sent = await open(tester, () => article(few: few));
    await menu(tester, '댓글 닫기');
    expect(find.text(why), findsOneWidget);
    expect(find.byType(AlertDialog), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 10));

    few = false;
    await menu(tester, '댓글 닫기');
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('관리자가 닫은 글은 글쓴이에게도 여는 메뉴가 없고, 내 댓글은 지우기만 된다', (tester) async {
    await open(tester, () => article(closed: 'MANAGER', may: false));
    expect(find.text('관리자가 댓글을 닫았습니다.'), findsOneWidget);
    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('댓글 열기'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('삭제'), findsOneWidget);
    expect(find.text('수정'), findsNothing);
  });

  testWidgets('로그인하지 않은 사람에게는 로그인하라는 줄 대신 닫혔다고 알린다', (tester) async {
    await open(tester, () => article(closed: 'AUTHOR', mine: false, may: false),
        login: false);
    expect(find.text('글쓴이가 댓글을 닫았습니다.'), findsOneWidget);
    expect(find.textContaining('댓글을 쓰려면'), findsNothing);
  });

  testWidgets('남의 글에는 닫는 메뉴가 없다(앱에는 관리 기능이 없음)', (tester) async {
    await open(tester, () => article(mine: false));
    if (find.byTooltip('글 메뉴').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('글 메뉴'));
      await tester.pumpAndSettle();
    }
    expect(find.text('댓글 닫기'), findsNothing);
  });
}
