import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/notification/notifications_screen.dart';
import 'package:javaboard_app/point/points_screen.dart';

import '../support/fake_server.dart';

/// 알림 목록, 누르면 그 댓글이나 화면으로 가기, 보던 자리 그대로 새 알림 받기.
void main() {
  Map<String, Object?> comment(int id, {bool read = false}) => {
        'id': id,
        'type': 'COMMENT',
        'label': '댓글',
        'actor': '철수',
        'sentence': '님이 내 글에 댓글을 남겼습니다.',
        'post': '내 글 제목',
        'summary': '남긴 말 $id',
        'read': read,
        'createdAt': '12-20 10:00',
      };

  Map<String, Object?> pageWith(List<Map<String, Object?>> items) => {
        'items': items,
        'nav': {'current': 1, 'total': 1},
        'unread': items.where((n) => n['read'] == false).length,
      };

  testWidgets('알림: 남긴 말과 누가·언제·어느 글을 두 줄로 보이고, 누르면 그 댓글 자리를 연다',
      (tester) async {
    phone(tester);
    final asked = <String>[], sent = <String>[];
    final unread = <int>[];
    final answers = {
      'GET /api/v1/notifications': pageWith([comment(5)]),
      'POST /api/v1/notifications/5/open': {
        'kind': 'ARTICLE',
        'link': '/boards/free/12#comment-70',
        'boardCode': 'free',
        'articleId': 12,
        'commentId': 70,
      },
    };
    await show(
        tester,
        NotificationsScreen(
            onUnread: unread.add,
            session: await sessionWith(answers,
                asked: asked,
                sent: sent,
                server: FakeServer(comments: 120, commentsPerPage: 50))));
    expect(find.text('알림'), findsOneWidget);
    expect(find.widgetWithText(Badge, '1'), findsOneWidget);
    expect(unread, [1]);
    expect(find.text('철수 · 댓글 · 12-20 10:00 · 내 글 제목'), findsOneWidget);

    answers['GET /api/v1/notifications'] = pageWith([comment(5, read: true)]);
    await tester.tap(find.text('남긴 말 5'));
    await tester.pumpAndSettle();
    expect(sent.single, startsWith('POST /api/v1/notifications/5/open'));
    expect(find.byType(ArticleScreen), findsOneWidget);
    // 70번은 둘째 쪽에 있습니다. 그 쪽까지만 받습니다.
    expect(find.text('댓글 내용 70').hitTestable(), findsOneWidget);
    expect(asked.where((a) => a.contains('/comments')),
        ['/api/v1/boards/free/articles/12/comments?page=2']);

    // 돌아오면 읽은 것으로 바뀌어 있습니다.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsNothing);
    expect(unread.last, 0);
  });

  testWidgets('알림: 찾은 댓글에만 3초 동안 옅은 바탕을 깔고, 없는 댓글이면 글을 처음부터 보인다',
      (tester) async {
    phone(tester);
    final session =
        await FakeServer(comments: 120, commentsPerPage: 50).session();
    Color? tone(int id) {
      final box = find.ancestor(
          of: find.text('댓글 내용 $id'), matching: find.byType(AnimatedContainer));
      if (box.evaluate().isEmpty) return null;
      final color =
          (tester.widget<AnimatedContainer>(box).decoration! as BoxDecoration)
              .color!;
      return color.a == 0 ? null : color;
    }

    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            session: session,
            boardCode: 'free',
            articleId: 12,
            commentId: 70)));
    // 한 화면씩 올라오며 찾으므로 프레임을 넉넉히 그립니다.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(tone(70), isNotNull);
    expect(tone(71), isNull);
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(tone(70), isNull);

    await show(
        tester,
        ArticleScreen(
            key: UniqueKey(),
            session: session,
            boardCode: 'free',
            articleId: 12,
            commentId: 999));
    expect(find.text('글 제목 12').hitTestable(), findsOneWidget);
  });

  testWidgets('알림: 사이트가 알리는 긴 문장은 자르지 않고, 포인트 알림은 포인트 화면을 연다', (tester) async {
    phone(tester);
    const sentence = '이 내 계정에 연결되었습니다. 내가 한 일이 아니면 마이페이지에서 연결을 끊고 비밀번호를 바꾸세요.';
    await show(
        tester,
        NotificationsScreen(
            session: await sessionWith({
          'GET /api/v1/notifications': pageWith([
            {
              ...comment(1),
              'type': 'AI_APP',
              'label': 'AI 앱',
              'actor': '새 AI 앱',
              'sentence': sentence,
              'post': null,
              'summary': 'Claude',
            },
            {
              ...comment(2),
              'type': 'POINT_GIFT',
              'label': '포인트',
              'sentence': '님이 포인트를 선물했습니다.',
              'post': null,
              'summary': '1,000점',
            },
          ]),
          'POST /api/v1/notifications/2/open': {
            'kind': 'POINTS',
            'link': '/my/points'
          },
          'GET /api/v1/me/points': {'rows': [], 'balance': 120},
        })));
    final long = find.text('새 AI 앱$sentence Claude');
    expect(tester.widget<Text>(long).maxLines, isNull);
    expect(tester.getSize(long).height, greaterThan(40));
    await tester.tap(find.text('철수님이 포인트를 선물했습니다. 1,000점'));
    await tester.pumpAndSettle();
    expect(find.byType(PointsScreen), findsOneWidget);
    expect(find.text('120점'), findsOneWidget);
  });

  testWidgets('알림: 탭을 다시 열면 보던 자리 그대로 새 알림을 받는다', (tester) async {
    phone(tester);
    final visits = ValueNotifier(0);
    addTearDown(visits.dispose);
    final answers = <String, Object?>{
      'GET /api/v1/notifications':
          pageWith([for (var id = 40; id > 0; id--) comment(id)]),
    };
    await show(
        tester,
        NotificationsScreen(
            session: await sessionWith(answers), visits: visits));
    await tester.drag(find.byType(ListView).first, const Offset(0, -900));
    await tester.pumpAndSettle();
    final place = tester.getTopLeft(find.text('남긴 말 20')).dy;

    answers['GET /api/v1/notifications'] = pageWith([
      for (var id = 40; id > 0; id--) comment(id, read: true),
    ]);
    visits.value++;
    await tester.pumpAndSettle();
    expect(find.byType(Badge), findsNothing);
    expect(tester.getTopLeft(find.text('남긴 말 20')).dy, place);

    // 받지 못하면 보던 것을 그대로 둡니다.
    answers['GET /api/v1/notifications'] = json({'detail': '잠시 뒤에'}, 503);
    visits.value++;
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('남긴 말 20')).dy, place);
  });

  testWidgets('알림: 지운 알림은 그 전에 물은 목록이 늦게 와도 다시 보이지 않는다', (tester) async {
    phone(tester);
    final visits = ValueNotifier(0);
    addTearDown(visits.dispose);
    final server = FakeServer();
    final session = await server.session();
    await show(tester, NotificationsScreen(session: session, visits: visits));
    expect(find.text('댓글 내용'), findsOneWidget);

    // 지우기를 서버가 처리하기 전에 다시 받은 목록에는 아직 그 알림이 있습니다.
    final deleting = Completer<void>();
    server.wait = (http.Request req) async {
      if (req.method == 'DELETE') await deleting.future;
    };
    await tester.tap(find.byTooltip('삭제').first);
    await tester.pump();
    visits.value++;
    await tester.pumpAndSettle();
    expect(find.text('댓글 내용'), findsNothing);
    expect(find.textContaining('AI 앱'), findsWidgets);

    // 지우지 못했으면 다시 보이고 알립니다([FakeServer]는 모르는 주소에 404).
    deleting.complete();
    await tester.pumpAndSettle();
    expect(find.text('댓글 내용'), findsOneWidget);
    expect(find.text('없음'), findsOneWidget);
  });
}
