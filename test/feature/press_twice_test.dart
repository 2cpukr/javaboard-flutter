import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/notification/notifications_screen.dart';

import '../support/fake_server.dart';

/// 통신이 느릴 때 빠르게 두 번 눌러도 한 번 누른 것과 같습니다.
void main() {
  /// 누르고 [gap] 뒤에 같은 자리를 한 번 더 누릅니다.
  Future<void> pressTwice(WidgetTester tester, Offset at,
      [Duration gap = const Duration(milliseconds: 150)]) async {
    await tester.tapAt(at);
    await tester.pump(gap);
    await tester.tapAt(at);
  }

  Map<String, Object?> notification(int id) => {
        'id': id,
        'type': 'COMMENT',
        'label': '댓글',
        'actor': '철수',
        'sentence': '님이 내 글에 댓글을 남겼습니다.',
        'post': '내 글 제목',
        'summary': '남긴 말 $id',
        'read': false,
        'createdAt': '12-20 10:00',
      };

  /// 알림 네 개. 누르면 [wait] 뒤에 그 번호의 글을 알려 줍니다. 지운 알림은 다시 주지 않습니다.
  Future<List<String>> notifications(WidgetTester tester,
      {Duration wait = Duration.zero}) async {
    phone(tester);
    final sent = <String>[];
    Object? rows(_) {
      final left = [
        for (var id = 1; id <= 4; id++)
          if (!sent
              .any((s) => s.startsWith('DELETE /api/v1/notifications/$id')))
            notification(id)
      ];
      return {
        'items': left,
        'nav': {'current': 1, 'total': 1},
        'unread': left.length,
      };
    }

    await show(
        tester,
        NotificationsScreen(
            session: await sessionWith({
          'GET /api/v1/notifications': rows,
          for (var id = 1; id <= 4; id++) ...{
            'DELETE /api/v1/notifications/$id': null,
            'POST /api/v1/notifications/$id/open': (_) => Future.delayed(
                wait,
                () =>
                    {'kind': 'ARTICLE', 'boardCode': 'free', 'articleId': id}),
          },
        }, sent: sent)));
    return sent;
  }

  testWidgets('알림: 삭제를 두 번 눌러도 올라온 다음 알림은 지우거나 열지 않는다', (tester) async {
    final sent = await notifications(tester);
    final bin = tester.getCenter(find.byTooltip('삭제').first);
    await pressTwice(tester, bin, const Duration(milliseconds: 350));
    await tester.pumpAndSettle();
    expect(sent, ['DELETE /api/v1/notifications/1 ']);
    expect(find.byType(NotificationTile), findsNWidgets(3));

    // 잠깐 뒤에 누르면 다음 것도 지웁니다.
    await tester.pump(const Duration(milliseconds: 500));
    await tester.tapAt(bin);
    await tester.pumpAndSettle();
    expect(find.byType(NotificationTile), findsNWidgets(2));
  });

  testWidgets('알림: 답이 늦을 때 두 번 눌러도 글을 한 번만 열고, 다른 알림을 누르면 그것만 연다',
      (tester) async {
    final sent =
        await notifications(tester, wait: const Duration(milliseconds: 600));
    await pressTwice(tester, tester.getCenter(find.text('남긴 말 1')));
    await tester.pumpAndSettle(const Duration(milliseconds: 700));
    expect(sent, hasLength(1));
    expect(find.byType(ArticleScreen, skipOffstage: false), findsOneWidget);

    await tester.pageBack();
    await tester.pumpAndSettle();
    await tester.tap(find.text('남긴 말 2'));
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tap(find.text('남긴 말 3'));
    await tester.pumpAndSettle(const Duration(milliseconds: 700));
    final open = find.byType(ArticleScreen, skipOffstage: false);
    expect(tester.widget<ArticleScreen>(open).articleId, 3);
  });

  testWidgets('글 목록: 답이 늦을 때 글쓰기를 두 번 눌러도 쓰는 화면을 하나만 연다', (tester) async {
    phone(tester);
    final server = FakeServer();
    final session = await server.session();
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    server.wait = (_) => Future.delayed(const Duration(milliseconds: 600));
    final write = find.byTooltip('글쓰기');
    await pressTwice(tester, tester.getCenter(write));
    await tester.pumpAndSettle(const Duration(milliseconds: 700));
    expect(
        find.byType(ArticleWriteScreen, skipOffstage: false), findsOneWidget);

    // 돌아와서 다시 누르면 또 엽니다.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    await tester.tap(write);
    await tester.pumpAndSettle(const Duration(milliseconds: 700));
    expect(find.byType(ArticleWriteScreen), findsOneWidget);
  });
}
