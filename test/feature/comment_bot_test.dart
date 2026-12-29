import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_screen.dart';

import '../support/fake_server.dart';

/// 댓글 봇의 댓글: 이름을 누르면 회원 메뉴 대신 동작 원칙이 뜨고, 신고할 것이 없습니다.
void main() {
  for (final login in [true, false]) {
    testWidgets('댓글 봇 이름을 누르면 동작 원칙이 뜬다(${login ? '회원' : '방문자'})',
        (tester) async {
      phone(tester);
      const rules = ['사람이 아니라 사이트의 자동 댓글입니다.', '회원마다 하루 1번까지 받습니다.'];
      final session = await sessionWith({
        'GET /api/v1/boards/free/articles/7': {
          'board': {'code': 'free', 'name': '자유게시판', 'reports': true},
          'article': {
            'id': 7,
            'title': '글',
            'author': '글쓴이',
            'writtenAt': '2026-12-26 09:00',
            'content': '본문',
          },
          'permissions': {'comment': true},
          'comments': {
            'items': [
              {
                'id': 1,
                'author': '댓글봇',
                'siteRules': rules,
                'writtenAt': '2026-12-26 10:01',
                'content': '축하합니다!',
              }
            ],
            'count': 1,
            'pages': {'current': 1, 'total': 1},
          },
        },
      }, login: login);
      await show(tester,
          ArticleScreen(session: session, boardCode: 'free', articleId: 7));
      expect(find.byTooltip('댓글 메뉴'), findsNothing);
      expect(find.text(rules.first), findsNothing);

      await tester.tap(find.text('댓글봇'));
      await tester.pumpAndSettle();
      for (final rule in rules) {
        expect(find.text(rule), findsOneWidget);
      }
      expect(find.text('쪽지 쓰기'), findsNothing);
      expect(tester.takeException(), isNull);
    });
  }
}
