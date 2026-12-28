import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/kept_files.dart';
import 'package:javaboard_app/api/recent_answers.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/auth_image.dart';

import '../support/fake_server.dart';
import '../support/photos.dart';

/// 서버와 주고받는 양: 한 번 받은 것을 다시 받지 않는지.
void main() {
  /// 기기에 둔 것이 남는 폰에서 켠 앱. 받은 주소를 [asked]에 남깁니다.
  ApiClient open(Map<String, KeptFiles> kept, List<String> asked) {
    final before = KeptFiles.open;
    KeptFiles.open = (space) => kept[space] ??= MemoryFiles();
    addTearDown(() => KeptFiles.open = before);
    return ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          asked.add('${req.url}');
          return http.Response.bytes(pngPhoto, 200);
        }));
  }

  test('배너와 아이콘 그림은 앱을 껐다 켜거나 로그인이 바뀌어도 다시 받지 않는다', () async {
    final kept = <String, KeptFiles>{}, asked = <String>[];
    for (var i = 0; i < 2; i++) {
      final api = open(kept, asked);
      for (final url in ['/site-images/a.png', '/level-icons/b.png']) {
        expect(await api.loadPhoto(url), pngPhoto);
      }
      await api.forgetLogin();
      expect(await api.loadPhoto('/site-images/a.png'), pngPhoto);
    }
    expect(asked, [
      'http://server/site-images/a.png',
      'http://server/level-icons/b.png',
    ]);
  });

  test('글 속 사진, 팝업 그림, 다른 사이트의 그림은 기기에 두지 않는다', () async {
    final kept = <String, KeptFiles>{}, asked = <String>[];
    final api = open(kept, asked);
    for (final url in [
      '/api/v1/files/images/1',
      '/popup-images/a.png',
      'http://other/site-images/a.png',
    ]) {
      await api.loadPhoto(url);
    }
    expect(kept['pictures'], isNull);
    expect(asked, hasLength(3));
  });

  testWidgets('같은 닉네임 아이콘은 여러 번 보여도 한 번만 받고, 못 받으면 다음에 다시 받는다', (tester) async {
    final asked = <String>[];
    var status = 404;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          asked.add(req.url.path);
          return http.Response.bytes(pngPhoto, status);
        }));
    Future<void> showNames() async {
      await tester.pumpWidget(const SizedBox());
      await tester.runAsync(() async {
        await tester.pumpWidget(MaterialApp(
            home: Column(children: [
          for (var i = 0; i < 3; i++)
            MemberName(const Author(name: '영희', icon: '/level-icons/i.png'),
                api: api, signedIn: true),
        ])));
        await Future<void>.delayed(const Duration(milliseconds: 100));
      });
      await tester.pump();
    }

    await showNames();
    expect(find.text('영희'), findsNWidgets(3));
    status = 200;
    await showNames();
    expect(find.text('영희'), findsNothing);
    await showNames();
    expect(asked, List.filled(2, '/level-icons/i.png'));
  });

  testWidgets('게시판 정보와 배너는 5분 동안 다시 묻지 않고, 로그인이 바뀌면 다시 묻는다', (tester) async {
    phone(tester);
    final server = FakeServer();
    final session = await server.session();
    Future<Iterable<String>> visit() async {
      server.asked.clear();
      await show(tester, const SizedBox());
      await show(
          tester,
          ArticleListScreen(
              session: session, board: const BoardItem('free', '자유게시판')));
      return server.asked.where((a) =>
          a == 'GET /api/v1/boards/free' || a.contains('slot=BOARD_TOP'));
    }

    expect(await visit(), hasLength(2));
    expect(await visit(), isEmpty);

    await session.login('me', 'pw');
    expect(await visit(), hasLength(2));

    final keepFor = RecentAnswers.keepFor;
    RecentAnswers.keepFor = Duration.zero;
    addTearDown(() => RecentAnswers.keepFor = keepFor);
    expect(await visit(), hasLength(2));
  });

  test('받지 못한 답은 기억하지 않는다', () async {
    final recent = RecentAnswers();
    var asked = 0;
    Future<dynamic> ask() async => ++asked == 1 ? throw Exception() : asked;
    await expectLater(recent.of('/a', ask), throwsException);
    expect(await recent.of('/a', ask), 2);
    expect(await recent.of('/a', ask), 2);
    expect(await recent.of('/a', ask, fresh: true), 3);
  });

  testWidgets('크기를 아는 사진은 받기 전에도 그 모양이라, 아직 먼 사진은 받지 않는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    String photo(int n, String size) =>
        '<p><img src="/api/v1/files/images/$n" alt="" $size></p>';
    Future<int> open(String size) async {
      asked.clear();
      await show(tester, const SizedBox());
      await show(
          tester,
          ArticleScreen(
              session: await sessionWith({
                'GET /api/v1/boards/free/articles/1': {
                  'article': {
                    'id': 1,
                    'title': '사진 글',
                    'author': '철수',
                    'date': '12-27',
                    'contentHtml':
                        [for (var n = 1; n <= 9; n++) photo(n, size)].join(),
                  },
                  'comments': {'items': <Object>[], 'count': 0},
                },
                for (var n = 1; n <= 9; n++)
                  'GET /api/v1/files/images/$n':
                      http.Response.bytes(pngPhoto, 200),
              }, asked: asked),
              boardCode: 'free',
              boardName: '자유게시판',
              articleId: 1));
      return asked.where((a) => a.contains('/files/images/')).length;
    }

    final unknown = await open('');
    final known = await open('width="600" height="800"');
    expect(known, lessThan(unknown));
    // 폭에 맞춰 줄여도 모양은 그대로입니다.
    final place = tester.getSize(find.byType(AuthImage).first);
    expect(place.width / place.height, closeTo(0.75, 0.01));
  });

  /// 글을 열고, 댓글 쪽을 물을 때마다 그때 함께 묻고 있는 수를 [together]에 남깁니다.
  Future<FakeServer> openPost(WidgetTester tester, List<int> together,
      {int? commentId}) async {
    phone(tester);
    final server = FakeServer(comments: 1000, commentsPerPage: 50);
    final session = await server.session();
    var now = 0;
    server.wait = (req) async {
      if (!req.url.path.endsWith('/comments') || req.method != 'GET') return;
      together.add(++now);
      await Future<void>.delayed(const Duration(milliseconds: 200));
      now--;
    };
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            session: session,
            boardCode: 'free',
            articleId: 7,
            commentId: commentId)));
    await tester.pumpAndSettle();
    return server;
  }

  testWidgets('댓글이 1,000개인 글에 댓글을 쓰면 뒤쪽 쪽을 여섯씩 함께 받아 빨리 보인다', (tester) async {
    final together = <int>[];
    final server = await openPost(tester, together);
    server.asked.clear();
    await tester.enterText(find.byType(TextField), '잘 읽었습니다');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pump();
    // 스무 쪽(2~21)을 네 번에 나눠 받습니다. 차례로 받으면 4초.
    for (var i = 0; i < 4; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
    await tester.pumpAndSettle();
    expect(find.text('댓글 내용 1001').hitTestable(), findsOneWidget);
    expect(together.where((n) => n == 1), hasLength(4));
    expect(together.reduce((a, b) => a > b ? a : b), 6);
    // 쪽마다 한 번만 묻습니다.
    final pages = [
      for (final a in server.asked)
        if (a.contains('?page=')) a.split('=').last
    ];
    expect(pages, [for (var page = 2; page <= 21; page++) '$page']);
  });

  testWidgets('알림에서 온 댓글이 앞쪽에 있으면 뒤쪽 쪽은 받지 않는다', (tester) async {
    final server = await openPost(tester, [], commentId: 120);
    expect(find.text('댓글 내용 120').hitTestable(), findsOneWidget);
    expect(server.asked.where((a) => a.contains('?page=')), [
      for (final page in [2, 3, 4]) endsWith('/comments?page=$page')
    ]);
  });
}
