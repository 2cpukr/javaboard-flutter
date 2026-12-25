import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/screens/home_shell.dart';

import '../support/fake_server.dart';

/// 열어 둔 탭을 다시 보거나 앱으로 돌아오면 새것을 받습니다.
void main() {
  Map<String, Object?> alerts(int unread) => {
        'items': [
          for (var id = unread; id > 0; id--)
            {
              'id': id,
              'type': 'COMMENT',
              'label': '댓글',
              'actor': '철수',
              'post': '내 글',
              'summary': '남긴 말 $id',
              'read': false,
            }
        ],
        'nav': {'current': 1, 'total': 1},
        'unread': unread,
      };

  Future<(Map<String, Object?>, List<String>)> open(WidgetTester tester,
      {int tab = 2}) async {
    phone(tester);
    final asked = <String>[];
    final answers = <String, Object?>{
      'GET /api/v1/notifications': alerts(1),
      'GET /api/v1/notifications/unread-count': {'unread': 1},
      'GET /api/v1/messages/unread-count': {'unread': 0},
    };
    await show(
        tester,
        HomeShell(
            session: await sessionWith(answers, asked: asked),
            initialTab: tab));
    asked.clear();
    return (answers, asked);
  }

  testWidgets('알림 탭을 다시 열면 새 알림이 보이고, 아래 숫자도 목록과 같다', (tester) async {
    final (answers, asked) = await open(tester);
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(asked.where((a) => a.startsWith('/api/v1/notifications?')), isEmpty);

    answers['GET /api/v1/notifications'] = alerts(2);
    await tester.tap(find.byTooltip('알림 (안 읽음 1)'));
    await tester.pumpAndSettle();
    expect(find.text('남긴 말 2'), findsOneWidget);
    // 수만 묻는 답은 아직 옛것(1)이어도, 받은 목록의 수를 씁니다.
    expect(find.byTooltip('알림 (안 읽음 2)'), findsOneWidget);
  });

  testWidgets('다른 앱에 갔다 돌아오면 보던 알림과 숫자를 다시 받는다', (tester) async {
    final (answers, asked) = await open(tester);
    Future<void> go(List<AppLifecycleState> states) async {
      states.forEach(tester.binding.handleAppLifecycleStateChanged);
      await tester.pumpAndSettle();
    }

    // 알림창을 내렸다 올린 것은 돌아온 것이 아닙니다.
    await go([AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(asked, isEmpty);

    answers['GET /api/v1/notifications'] = alerts(3);
    answers['GET /api/v1/messages/unread-count'] = {'unread': 7};
    await go([
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);
    expect(asked, isEmpty);
    await go([
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);
    expect(find.text('남긴 말 3'), findsOneWidget);
    expect(find.byTooltip('알림 (안 읽음 3)'), findsOneWidget);
    expect(find.byTooltip('쪽지 (안 읽음 7)'), findsOneWidget);
  });

  testWidgets('쪽지를 읽고 돌아오면 그 쪽지의 알림을 센 숫자도 줄어든다', (tester) async {
    final (answers, asked) = await open(tester, tab: 3);
    expect(find.byTooltip('알림 (안 읽음 1)'), findsOneWidget);
    answers['GET /api/v1/messages/1'] = {
      'id': 1,
      'box': 'inbox',
      'counterpart': '철수',
      'title': '안녕하세요',
      'content': '내용',
      'sentAt': '2026-12-21 10:00:12',
    };
    await tester.tap(find.text('글 제목 1'));
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요'), findsOneWidget);

    answers['GET /api/v1/messages'] = {'rows': <Object>[], 'unread': 0};
    answers['GET /api/v1/notifications/unread-count'] = {'unread': 0};
    asked.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('알림'), findsOneWidget);
    expect(find.byTooltip('쪽지'), findsOneWidget);
    // 쪽지 수는 목록과 함께 오므로 따로 묻지 않습니다.
    expect(asked, [
      '/api/v1/messages?box=inbox&page=1',
      '/api/v1/notifications/unread-count',
    ]);
  });
}
