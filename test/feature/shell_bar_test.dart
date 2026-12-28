import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/board_models.dart';
import 'package:javaboard_app/board/written_at.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/notification/notifications_screen.dart';

import '../support/fake_server.dart';

/// 아래 메뉴: 글 목록에서도 그대로 있고, 글 보기는 댓글 칸이 그 자리에 있습니다.
void main() {
  testWidgets('아래 메뉴는 이름을 보이고, 글 목록에서 바로 다른 탭으로 간다', (tester) async {
    phone(tester);
    await show(
        tester,
        HomeShell(
            session: await sessionWith({
              'GET /api/v1/me/unread': {'notifications': 3, 'messages': 0},
            }),
            initialTab: 1));
    for (final name in ['홈', '알림', '쪽지', '마이페이지']) {
      expect(find.text(name).hitTestable(), findsOneWidget);
    }
    await tester.tap(find.text('자유게시판'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListScreen), findsOneWidget);
    final bar = find.byType(NavigationBar);
    expect(bar, findsOneWidget);
    expect(tester.widget<NavigationBar>(bar).selectedIndex, 1);
    expect(find.byTooltip('알림 (안 읽음 3)'), findsOneWidget);

    await tester.tap(find.byTooltip('알림 (안 읽음 3)'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListScreen), findsNothing);
    expect(find.byType(NotificationsScreen), findsOneWidget);
    expect(tester.widget<NavigationBar>(bar).selectedIndex, 2);

    // 지금 탭을 눌러도 목록을 닫고 그 탭으로 돌아갑니다.
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('자유게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleListScreen), findsNothing);
  });

  testWidgets('글 보기에는 아래 메뉴가 없다', (tester) async {
    phone(tester);
    await show(tester, HomeShell(session: await FakeServer().session()));
    await tester.tap(find.text('글 제목 1').first);
    await tester.pumpAndSettle();
    expect(find.byType(ArticleScreen), findsOneWidget);
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('앱의 뼈대 없이 연 글 목록에는 아래 메뉴가 없다', (tester) async {
    phone(tester);
    await show(
        tester,
        ArticleListScreen(
            session: await FakeServer().session(),
            board: const BoardItem('free', '자유게시판')));
    expect(find.byType(NavigationBar), findsNothing);
  });

  testWidgets('알림: 모두 읽음은 바로, 전체 삭제는 물어본 뒤에', (tester) async {
    phone(tester);
    final sent = <String>[];
    await show(
        tester,
        NotificationsScreen(
            session: await sessionWith({
          'POST /api/v1/notifications/read-all': null,
          'DELETE /api/v1/notifications': null,
        }, sent: sent)));
    await tester.tap(find.text('모두 읽음'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('/notifications/read-all'));
    sent.clear();
    await tester.tap(find.text('전체 삭제'));
    await tester.pumpAndSettle();
    expect(find.text('알림을 모두 삭제할까요?'), findsOneWidget);
    expect(sent, isEmpty);
  });

  test('쓴 때: 올해 것은 연도를 뺀다', () {
    final now = DateTime(2026, 12, 28);
    expect(withoutThisYear('2026-12-28 18:30', now: now), '12-28 18:30');
    expect(withoutThisYear('2025-12-28 18:30', now: now), '2025-12-28 18:30');
    expect(withoutThisYear('', now: now), '');
  });
}
