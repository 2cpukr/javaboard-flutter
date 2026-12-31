import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/home/home_data.dart';
import 'package:javaboard_app/home/home_shell.dart';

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
      'GET /api/v1/me/unread': {'notifications': 1, 'messages': 0},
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
    // 알림창을 내렸다 올린 것은 돌아온 것이 아닙니다.
    await goThrough(
        tester, [AppLifecycleState.inactive, AppLifecycleState.resumed]);
    expect(asked, isEmpty);

    answers['GET /api/v1/notifications'] = alerts(3);
    answers['GET /api/v1/me/unread'] = {'notifications': 1, 'messages': 7};
    await leaveApp(tester);
    expect(asked, isEmpty);
    await comeBack(tester);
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
    await tester.tap(findTitle('글 제목 1'));
    await tester.pumpAndSettle();
    expect(find.text('안녕하세요'), findsOneWidget);

    answers['GET /api/v1/messages'] = {'rows': <Object>[], 'unread': 0};
    answers['GET /api/v1/me/unread'] = {'notifications': 0, 'messages': 1};
    asked.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byTooltip('알림'), findsOneWidget);
    expect(find.byTooltip('쪽지'), findsOneWidget);
    // 보고 있는 쪽지의 수는 목록과 함께 온 것(0)을 씁니다.
    expect(asked, [
      '/api/v1/messages?box=inbox&page=1',
      '/api/v1/me/unread',
    ]);
  });

  Map<String, Object?> post(int id) => {
        'boardCode': 'free',
        'boardName': '자유게시판',
        'article': {
          'id': id,
          'title': '글 $id',
          'author': '철수',
          'date': '12-21'
        },
      };

  /// 가장 새 글이 [newest]번일 때의 첫 화면과 이어 받는 글.
  Map<String, Object?> posts(int newest) => {
        'GET /api/v1/home': {
          'recent': [for (var id = newest; id > newest - 10; id--) post(id)],
        },
        'GET /api/v1/recent': (http.Request req) {
          final page = int.parse(req.url.queryParameters['page']!);
          return {
            'rows': [
              for (var id = newest; id > newest - 20; id--)
                post(id - 20 * (page - 1))
            ],
            'page': page,
            'totalPages': 5,
          };
        },
      };

  /// 글이 100번까지 있는 첫 화면. 돌아왔을 때 첫 화면 글을 받은 지 10분이 지난 것으로 합니다.
  Future<(Map<String, Object?>, List<String>)> openHome(WidgetTester tester,
      {Map<String, Object?>? first, Duration keepFor = Duration.zero}) async {
    phone(tester);
    final before = HomeData.keepFor;
    HomeData.keepFor = keepFor;
    addTearDown(() => HomeData.keepFor = before);
    final asked = <String>[];
    final answers = first ?? posts(100);
    await show(
        tester, HomeShell(session: await sessionWith(answers, asked: asked)));
    asked.clear();
    return (answers, asked);
  }

  /// 화면에 보이는 글 제목을 위에서부터.
  List<String> titles(WidgetTester tester) => [
        for (final text in tester.widgetList<Text>(find.descendant(
            of: find.byType(ListView), matching: find.byType(Text))))
          if ('${text.data ?? text.textSpan?.toPlainText()}' case final title
              when title.startsWith('글 '))
            title
      ];

  testWidgets('첫 화면 글: 받은 지 10분이 안 됐으면 그대로 두고, 지났으면 새로 받는다', (tester) async {
    expect(HomeData.keepFor, const Duration(minutes: 10));
    final (answers, asked) =
        await openHome(tester, keepFor: const Duration(minutes: 1));
    answers.addAll(posts(103));
    await leaveApp(tester);
    await comeBack(tester);
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(asked, isNot(contains('/api/v1/home')));

    HomeData.keepFor = Duration.zero;
    await leaveApp(tester);
    await comeBack(tester);
    expect(asked.where((a) => a == '/api/v1/home'), hasLength(1));
    expect(asked, isNot(contains('/api/v1/boards')));
    HomeData.keepFor = const Duration(minutes: 1);
    await tester.tap(find.byTooltip('홈'));
    await tester.pumpAndSettle();
    expect(titles(tester).take(4), ['글 103', '글 102', '글 101', '글 100']);
    expect(asked.where((a) => a == '/api/v1/home'), hasLength(1));
  });

  testWidgets('새 글을 올리고 돌아오면 10분이 안 됐어도 첫 화면에 바로 보인다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final answers = posts(100);
    final session = await sessionWith(answers, asked: asked);
    await show(tester, HomeShell(session: session));
    asked.clear();
    await tester.tap(find.text('글 100'));
    await tester.pumpAndSettle();
    answers.addAll(posts(101));
    session.edited.posted();
    await tester.pumpAndSettle();
    expect(asked, isNot(contains('/api/v1/home')), reason: '보이지 않는 동안은 묻지 않음');
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('글 101'), findsOneWidget);
    expect(asked.where((a) => a == '/api/v1/home'), hasLength(1));

    // 한 번 받았으면 다음에는 다시 묻지 않습니다.
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(asked.where((a) => a == '/api/v1/home'), hasLength(1));
  });

  testWidgets('장터의 일반판매를 켜고 돌아오면 첫 화면을 바로 새로 받는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final answers = posts(100);
    final session = await sessionWith(answers, asked: asked);
    await show(tester, HomeShell(session: session));
    asked.clear();
    await tester.tap(find.text('글 100'));
    await tester.pumpAndSettle();
    answers.addAll(posts(99));
    session.edited.chosen();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('글 100'), findsNothing, reason: '판매자 그룹의 글');
    expect(find.text('글 99'), findsOneWidget);
    expect(asked.where((a) => a == '/api/v1/home'), hasLength(1));
  });

  test('일반판매가 바뀌면 이어 받아 둔 오래된 글도 남기지 않는다', () {
    Map<String, dynamic> home(List<int> ids) => {
          'recent': [
            for (final id in ids)
              {
                'article': {'id': id}
              }
          ]
        };
    List<Object?> ids(HomePosts posts) =>
        [for (final article in posts.articles) article['id']];
    final api = ApiClient(baseUrl: 'http://test');
    final kept = HomePosts(api, home([9, 8, 7, 6, 5]));
    kept.renew(HomePosts(api, home([9, 7])));
    expect(ids(kept), [9, 7, 6, 5]);
    kept.renew(HomePosts(api, home([9, 7])), keepOlder: false);
    expect(ids(kept), [9, 7]);
  });

  testWidgets('첫 화면을 내려 보다 돌아오면 새 글이 위에 더해지고 보던 글은 그 자리에 있다', (tester) async {
    final (answers, _) = await openHome(tester);
    for (var i = 0; i < 4; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    final reading = find.text(titles(tester)[3]);
    final place = tester.getTopLeft(reading);

    answers.addAll(posts(103));
    await leaveApp(tester);
    await comeBack(tester);
    expect(tester.getTopLeft(reading), place);

    // 위에서 끝까지 빠지거나 두 번 나오는 글이 없습니다.
    await tester.fling(find.byType(ListView), const Offset(0, 5000), 9000);
    await tester.pumpAndSettle();
    final all = <String>[];
    for (var i = 0; i < 16; i++) {
      all.addAll(titles(tester).where((title) => !all.contains(title)));
      await tester.drag(find.byType(ListView), const Offset(0, -400));
      await tester.pumpAndSettle();
    }
    expect(all, [for (var id = 103; id > 103 - all.length; id--) '글 $id']);
    expect(all.length, greaterThan(60));
  });

  testWidgets('첫 화면: 새 글이 많아 보던 글과 이어지지 않으면 맨 위부터 보인다', (tester) async {
    final (answers, _) = await openHome(tester);
    for (var i = 0; i < 3; i++) {
      await tester.drag(find.byType(ListView), const Offset(0, -500));
      await tester.pumpAndSettle();
    }
    expect(titles(tester), isNot(contains('글 100')));
    answers.addAll(posts(150));
    await leaveApp(tester);
    await comeBack(tester);
    expect(titles(tester).first, '글 150');
  });

  testWidgets('첫 화면: 돌아왔을 때 받지 못하면 보던 글이 그대로 있고, 다음에 다시 받는다', (tester) async {
    final (answers, _) = await openHome(tester);
    answers['GET /api/v1/home'] = json({'detail': '점검 중입니다.'}, 503);
    await leaveApp(tester);
    await comeBack(tester);
    expect(titles(tester).first, '글 100');
    answers.addAll(posts(101));
    await tester.tap(find.byTooltip('홈'));
    await tester.pumpAndSettle();
    expect(titles(tester).first, '글 101');
  });

  testWidgets('인터넷이 끊긴 채 켠 앱: 이어진 뒤 돌아오면 누르지 않아도 첫 화면이 나온다', (tester) async {
    final (answers, _) = await openHome(tester,
        first: {'GET /api/v1/home': json({}, 503)},
        keepFor: const Duration(minutes: 1));
    expect(find.textContaining('서버에 연결하지 못했습니다'), findsOneWidget);
    answers.addAll(posts(100));
    await leaveApp(tester);
    await comeBack(tester);
    expect(titles(tester).first, '글 100');
  });
}
