import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/photo_cache.dart';
import 'package:javaboard_app/board/article_body.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/message/message_write_screen.dart';
import 'package:javaboard_app/message/messages_screen.dart';
import 'package:javaboard_app/photo/auth_image.dart';
import 'package:javaboard_app/widgets/code_block.dart';
import 'package:javaboard_app/widgets/code_colors.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';
import '../support/one_phone.dart';

/// 성능은 시간 대신 "서버에 몇 번 묻는지"와 "한 번에 몇 줄을 그리는지"를 잽니다
/// (시간은 돌리는 컴퓨터에 따라 달라 가끔 실패함).
void main() {
  testWidgets('첫 화면: 필요한 것만 한 번씩 묻고, 열지 않은 탭은 묻지 않는다', (tester) async {
    phone(tester);
    final server = FakeServer();
    await show(tester, HomeShell(session: await server.session()));
    expect(server.asked..sort(), [
      'GET /api/v1/banners?slot=HOME_TOP',
      'GET /api/v1/boards',
      'GET /api/v1/home',
      'GET /api/v1/messages/unread-count',
      'GET /api/v1/notifications/unread-count',
      'GET /api/v1/popups?home=true',
    ]);
  });

  testWidgets('첫 화면: 앱 설정이나 배너의 답이 늦어도 글은 1초 안에 보인다', (tester) async {
    for (final slow in ['/api/v1/app', '/api/v1/banners']) {
      final phone = OnePhone(tester);
      final answer = Completer<void>();
      await phone.open(
          FakeServer()
            ..wait =
                (req) => req.url.path == slow ? answer.future : Future.value(),
          settle: false);
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('글 제목 1'), findsOneWidget, reason: slow);
      answer.complete();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('다시 켜기: 지난번 글을 먼저 보여도 서버에는 한 번씩만 묻는다', (tester) async {
    final phone = OnePhone(tester);
    await phone.logIn();
    await phone.open(FakeServer());
    final server = FakeServer();
    await phone.open(server);
    for (final path in ['app', 'home', 'boards', 'banners?slot=HOME_TOP']) {
      expect(server.asked.where((a) => a == 'GET /api/v1/$path'), hasLength(1),
          reason: path);
    }
  });

  testWidgets('최근 탭: 끝까지 내려도 쪽마다 한 번씩만 묻고, 화면 근처의 줄만 그린다', (tester) async {
    phone(tester);
    final server = FakeServer();
    await show(tester, HomeShell(session: await server.session()));
    await tester.tap(find.text('최근'));
    await tester.pumpAndSettle();
    server.asked.clear();
    for (var i = 0; i < 15; i++) {
      await tester.fling(find.byType(ListView), const Offset(0, -2000), 5000);
      await tester.pumpAndSettle();
    }
    expect(find.text('글 제목 60'), findsOneWidget);
    expect(server.asked, [
      for (var page = 1; page <= 3; page++) 'GET /api/v1/recent?page=$page',
    ]);
    expect(
      find.byType(ArticleTile, skipOffstage: false).evaluate().length,
      lessThan(25),
    );
  });

  test('아주 긴 글에서 주소를 찾아도 느려지지 않는다', () {
    // 길이의 제곱만큼 걸리면 몇 분이 걸리는 글들. 지금은 0.1초쯤이라 넉넉한 한도로 봅니다.
    final watch = Stopwatch()..start();
    for (final text in [
      'https://a.kr/${'(' * 200000}',
      'https://a.kr/${')' * 200000}',
      'https://' * 25000,
      'https://a.kr ' * 15000,
      '가' * 200000,
    ]) {
      linkParts(text);
    }
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });

  testWidgets('색을 찾기 오래 걸리는 코드도 화면을 멈추지 않고, 그 코드만 색 없이 보인다', (tester) async {
    // 빈 줄이 아주 많으면 언어를 짐작하는 데 몇 초가 걸립니다.
    const server = 'server {\n  listen 80;\n}';
    final slow = '$server${'\n' * 19000}';
    final watch = Stopwatch()..start();
    int colors(int block) {
      final text = tester.widget<Text>(find
          .descendant(
              of: find.byType(CodeBlock).at(block), matching: find.byType(Text))
          .first);
      return (text.textSpan! as TextSpan).children!.length;
    }

    await tester.runAsync(() async {
      await tester.pumpWidget(MaterialApp(
          home: SingleChildScrollView(
              child: Column(
                  children: [CodeBlock(slow), const CodeBlock(server)]))));
      // 색을 기다리지 않고 바로 그립니다.
      expect(watch.elapsed, lessThan(CodeColors.limit * 3));
      expect(find.byType(CodeBlock), findsNWidgets(2));
      while (colors(1) == 1) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    expect(colors(0), 1);
  });

  testWidgets('글 목록: 열 때 첫 쪽만, 끝까지 내리면 쪽마다 한 번씩만 묻는다', (tester) async {
    phone(tester);
    final server = FakeServer();
    await show(
      tester,
      ArticleListScreen(
        session: await server.session(),
        board: const BoardItem('free', '자유게시판'),
      ),
    );
    List<String> pages() => [
          for (final a in server.asked)
            if (a.startsWith('GET /api/v1/boards/free/articles?')) a,
        ];
    expect(pages(), ['GET /api/v1/boards/free/articles?page=1']);
    for (var i = 0; i < 30; i++) {
      await tester.fling(
        find.byType(ListView).first,
        const Offset(0, -2000),
        5000,
      );
      await tester.pumpAndSettle();
    }
    expect(pages(), [
      for (var page = 1; page <= 5; page++)
        'GET /api/v1/boards/free/articles?page=$page',
    ]);
    // 100줄을 받았어도 화면 근처의 줄만 그립니다.
    expect(
      find.byType(ArticleTile, skipOffstage: false).evaluate().length,
      lessThan(40),
    );
  });

  testWidgets('쪽지함: 골라 지우면 보던 쪽지함만 한 번 다시 묻는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final session = await sessionWith({
      'POST /api/v1/messages/delete': {'count': 1},
    }, asked: asked);
    await show(tester, MessagesScreen(session: session));
    // 다른 쪽지함도 한 번 열어 둡니다.
    for (final tab in ['보낸 쪽지', '받은 쪽지']) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
    }
    asked.clear();
    await tester.longPress(find.text('글 제목 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(asked, ['/api/v1/messages?box=inbox&page=1']);
  });

  testWidgets('쪽지 쓰기: 닉네임은 적는 동안 묻지 않고, 다음 칸으로 갈 때 한 번만 묻는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final session = await sessionWith({
      'GET /api/v1/messages/recipients/check': {
        'nickname': '철수',
        'available': true
      },
      'POST /api/v1/messages': {'sent': 1},
    }, asked: asked);
    await show(tester, MessageWriteScreen(session: session));
    asked.clear();
    final fields = find.byType(TextField);
    for (final typed in ['ㅊ', '처', '철', '철수']) {
      await tester.enterText(fields.at(0), typed);
      await tester.pumpAndSettle();
    }
    expect(asked, isEmpty);
    await tester.enterText(fields.at(1), '제목');
    await tester.pumpAndSettle();
    await tester.enterText(fields.at(2), '내용');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(asked, hasLength(1));
  });

  testWidgets('글 보기: 댓글이 500개여도 화면 근처의 댓글만 그린다', (tester) async {
    phone(tester);
    final server = FakeServer(comments: 500);
    await show(
      tester,
      ArticleScreen(
        session: await server.session(),
        boardCode: 'free',
        articleId: 7,
      ),
    );
    expect(
      find.byType(MemberName, skipOffstage: false).evaluate().length,
      lessThan(40),
    );
    expect(server.asked.where((a) => a.contains('/articles/7')), hasLength(1));
  });

  for (final html in [true, false]) {
    testWidgets(
      '글 보기: 사진이 20장이어도 화면 가까운 것만 받고, 내리면 이어서 받는다(${html ? '편집기' : '첨부'})',
      (tester) async {
        phone(tester);
        final asked = <String>[];
        final api = ApiClient(
          baseUrl: 'http://server',
          client: MockClient((r) async {
            asked.add(r.url.path);
            return http.Response.bytes([1], 200);
          }),
        );
        final article = ArticleDetail.from({
          'article': {
            'id': 1,
            'title': '사진 글',
            if (html)
              'contentHtml': [
                for (var i = 0; i < 20; i++) '<p>글</p><img src="/p/$i">',
              ].join(),
          },
          if (!html)
            'attachments': {
              'images': [
                for (var i = 0; i < 20; i++)
                  {'id': i, 'name': 'p$i', 'imageUrl': '/p/$i', 'image': true},
              ],
            },
        });
        await show(
          tester,
          Scaffold(
            body: ListView(
              children: [ArticleBody(article: article, api: api)],
            ),
          ),
        );
        expect(asked, contains('/p/0'));
        expect(asked, isNot(contains('/p/19')));
        final atFirst = asked.length;
        for (var i = 0; i < 20; i++) {
          await tester.drag(find.byType(ListView), const Offset(0, -300));
          await tester.pumpAndSettle();
        }
        expect(asked.length, greaterThan(atFirst));
        expect(
          asked..sort(),
          [for (var i = 0; i < 20; i++) '/p/$i']..sort(),
          reason: '사진마다 한 번씩',
        );
      },
    );
  }

  testWidgets('알림이 알려 준 댓글로 갈 때 지나치는 본문 사진은 받지 않는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': {
        'article': {
          'id': 7,
          'title': '사진 글',
          'contentHtml': [
            for (var i = 0; i < 20; i++) '<p>글</p><img src="/p/$i">',
          ].join(),
        },
        'comments': {
          'items': [
            for (var i = 1; i <= 30; i++)
              {'id': i, 'author': '회원$i', 'content': '댓글 내용 $i'},
          ],
          'count': 30,
        },
      },
    }, asked: asked);
    await show(
      tester,
      ArticleScreen(
        session: session,
        boardCode: 'free',
        articleId: 7,
        commentId: 20,
      ),
    );
    expect(find.text('댓글 내용 20').hitTestable(), findsOneWidget);
    final photos = asked.where((a) => a.startsWith('/p/'));
    expect(photos, isNot(contains('/p/10')));
    expect(photos.length, lessThan(8));
  });

  testWidgets('사진: 화면을 다시 그려도 한 번만 받는다', (tester) async {
    var asked = 0;
    final api = ApiClient(
      baseUrl: 'http://server',
      client: MockClient((_) async {
        asked++;
        return http.Response.bytes([1], 200);
      }),
    );
    for (var i = 0; i < 3; i++) {
      await show(tester, Scaffold(body: AuthImage('/a.png', api: api)));
    }
    expect(asked, 1);
  });

  testWidgets('사진: 스크롤로 벗어났다 돌아와도 한 번만 받는다', (tester) async {
    phone(tester);
    var asked = 0;
    final api = ApiClient(
      baseUrl: 'http://server',
      client: MockClient((_) async {
        asked++;
        return http.Response.bytes([1], 200);
      }),
    );
    await show(
      tester,
      Scaffold(
        body: ListView(
          children: [
            AuthImage('/a.png', api: api),
            const SizedBox(height: 5000),
          ],
        ),
      ),
    );
    await tester.drag(find.byType(ListView), const Offset(0, -3000));
    await tester.pumpAndSettle();
    expect(find.byType(AuthImage), findsNothing);
    await tester.drag(find.byType(ListView), const Offset(0, 3000));
    await tester.pumpAndSettle();
    expect(find.byType(AuthImage), findsOneWidget);
    expect(asked, 1);
  });

  test('받아 둔 사진은 한도를 넘으면 오래 안 본 것부터 버린다', () {
    final photos = PhotoCache(maxBytes: 10);
    photos['a'] = Uint8List(4);
    photos['b'] = Uint8List(4);
    photos['a'];
    photos['c'] = Uint8List(4);
    expect(photos['a'], isNotNull);
    expect(photos['b'], isNull);
    expect(photos['c'], isNotNull);
    photos['big'] = Uint8List(11);
    expect(photos['big'], isNull);
  });
}
