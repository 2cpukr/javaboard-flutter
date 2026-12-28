import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_models.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';

import '../support/fake_server.dart';

/// 댓글이 달리면 수정을 막고, 비밀글을 댓글 단 회원도 보는 게시판(견적 게시판).
void main() {
  const readers = '나와 댓글 단 회원, 관리자만 봅니다';
  const board = {
    'board': {
      'secretMode': 'OPTIONAL',
      'listScope': 'ALL',
      'secretPostsShared': true
    },
    'permissions': {'write': true, 'comment': true},
    'postForm': true,
  };
  Map<String, dynamic> article({bool secret = false, bool locked = true}) => {
        'article': {
          'id': 7,
          'title': '견적',
          'content': '사양',
          'mine': true,
          'secret': secret
        },
        'permissions': {'comment': true},
        'own': {
          if (locked) 'editRefusal': '댓글이 달린 글은 수정할 수 없습니다.',
          if (locked) 'secretAsk': '비밀글로 바꿀까요? $readers.',
          'secretReaders': readers,
        },
      };

  testWidgets('댓글이 달린 글은 까닭을 알리고, 비밀글로는 바꾼다', (tester) async {
    phone(tester);
    final sent = <String>[];
    var secret = false;
    final session = await sessionWith({
      'GET /api/v1/boards/free': board,
      'GET /api/v1/boards/free/articles/7': (_) => article(secret: secret),
      'PUT /api/v1/boards/free/articles/7/secret': (_) {
        secret = true;
        return {'secret': true};
      },
    }, sent: sent);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(find.text('댓글이 달린 글은 수정할 수 없습니다.'), findsOneWidget);
    expect(find.byType(ArticleWriteScreen), findsNothing);
    await tester.pumpAndSettle(const Duration(seconds: 10));

    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('비밀글로'));
    await tester.pumpAndSettle();
    expect(find.textContaining(readers), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '비밀글로'));
    await tester.pumpAndSettle();
    expect(
        sent.last, 'PUT /api/v1/boards/free/articles/7/secret {"secret":true}');
    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('비밀글 해제'), findsOneWidget);
  });

  testWidgets('글쓰기의 물음표가 비밀글을 볼 사람을 말한다', (tester) async {
    phone(tester);
    final session = await sessionWith({});
    Future<void> open(BoardInfo info, [ArticleDetail? editing]) async {
      await show(
          tester,
          ArticleWriteScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'free',
              board: info,
              editing: editing));
      await tester.pumpAndSettle();
    }

    final shared = BoardInfo.from(board);
    await open(shared);
    await tester.tap(find.byTooltip('비밀글 설명'));
    await tester.pumpAndSettle();
    expect(find.text('비밀글로 하면 나와 관리자만 봅니다.'), findsOneWidget);
    await open(shared, ArticleDetail.from(article(locked: false)));
    await tester.tap(find.byTooltip('비밀글 설명'));
    await tester.pumpAndSettle();
    expect(find.text('비밀글로 하면 $readers.'), findsOneWidget);
    await open(const BoardInfo(secretChoice: true));
    expect(find.byTooltip('비밀글 설명'), findsNothing);
  });
}
