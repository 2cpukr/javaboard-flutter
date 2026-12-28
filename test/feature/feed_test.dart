import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/widgets/search_row.dart';

import '../support/fake_server.dart';

/// 첫 화면과 게시판 탭: "최근"이 이어지기, 뒤로 가기, 로그인이 바뀌면 다시 받기.
void main() {
  Future<void> openRecent(WidgetTester tester) async {
    await tester.tap(find.text('최근'));
    await tester.pumpAndSettle();
  }

  Future<void> scroll(WidgetTester tester, [double by = 600]) async {
    await tester.drag(find.byType(ListView), Offset(0, -by));
    await tester.pumpAndSettle();
  }

  testWidgets('최근: 내리면 다음 글이 이어지고, 이미 보인 글은 또 나오지 않는다', (tester) async {
    phone(tester);
    final asked = <String>[];
    final session = await sessionWith({}, asked: asked);
    await show(tester, HomeShell(session: session));
    await openRecent(tester);
    // 첫 화면에 온 글이 화면을 채우지 못하면 한 쪽만 이어 받습니다.
    expect(asked.where((a) => a.contains('/recent')).length, lessThan(2));

    // 첫 화면에 온 글은 1~10, 이어 받은 첫 쪽은 1~20입니다.
    final titles = <String>[];
    for (var i = 0; i < 12; i++) {
      for (final text in tester.widgetList<Text>(find.descendant(
          of: find.byType(ListView), matching: find.byType(Text)))) {
        final title = text.data ?? text.textSpan!.toPlainText();
        if (title.startsWith('글 제목 ') && !titles.contains(title)) {
          titles.add(title);
        }
      }
      expect(find.text('글 제목 10').evaluate(), hasLength(lessThan(2)));
      await scroll(tester);
    }
    expect(titles, [for (var i = 1; i <= 60; i++) '글 제목 $i']);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });

  testWidgets('최근: 화면이 커서 내릴 것이 없으면(태블릿) 저절로 이어 받는다', (tester) async {
    phone(tester, size: const Size(1024, 1366));
    final asked = <String>[];
    final session = await sessionWith({}, asked: asked);
    await show(tester, HomeShell(session: session));
    await openRecent(tester);
    expect(
        asked.where((a) => a.contains('/recent')), ['/api/v1/recent?page=1']);
    expect(find.text('글 제목 11'), findsOneWidget);
  });

  testWidgets('최근: 이어 받지 못하면 알리고, 다시 시도하면 이어진다', (tester) async {
    phone(tester);
    var down = true;
    final asked = <String>[];
    final session = await sessionWith({
      'GET /api/v1/recent': (http.Request req) => down
          ? json({'detail': '점검 중입니다.'}, 503)
          : {
              'rows': [
                {
                  'boardCode': 'free',
                  'boardName': '자유게시판',
                  'article': {'id': 77, 'title': '이어 받은 글'}
                }
              ],
              'page': 1,
              'totalPages': 1,
            }
    }, asked: asked);
    await show(tester, HomeShell(session: session));
    await openRecent(tester);
    await scroll(tester);
    await scroll(tester);
    expect(find.text('글을 더 불러오지 못했습니다.'), findsOneWidget);
    expect(find.text('글 제목 10'), findsOneWidget);
    // 실패한 채로 내려도 서버에 거듭 묻지 않습니다.
    expect(asked.where((a) => a.contains('/recent')), hasLength(1));

    down = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('이어 받은 글'), findsOneWidget);
    expect(find.text('글을 더 불러오지 못했습니다.'), findsNothing);
  });

  testWidgets('안드로이드의 뒤로 가기: 다른 탭에서는 홈으로, 홈에서는 앱을 나간다', (tester) async {
    phone(tester);
    await show(tester, HomeShell(session: await FakeServer().session()));
    int tab() =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('마이페이지'));
    await tester.pumpAndSettle();
    expect(tab(), 4);
    expect(await tester.binding.handlePopRoute(), isTrue);
    await tester.pumpAndSettle();
    expect(tab(), 0);
    expect(await tester.binding.handlePopRoute(), isFalse);
  });

  testWidgets('쪽지를 고르거나 찾는 중의 뒤로 가기: 그것만 끝나고, 한 번 더 누르면 홈으로 간다',
      (tester) async {
    phone(tester);
    await show(tester,
        HomeShell(session: await FakeServer().session(), initialTab: 3));
    Future<bool> back() async {
      final used = await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      return used;
    }

    int tab() =>
        tester.widget<NavigationBar>(find.byType(NavigationBar)).selectedIndex;
    Future<void> pick() async {
      await tester.longPress(find.text('글 제목 1'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('고르기 끝내기'), findsOneWidget);
    }

    await pick();
    expect(await back(), isTrue);
    expect(find.byTooltip('고르기 끝내기'), findsNothing);
    expect(tab(), 3);
    expect(await back(), isTrue);
    expect(tab(), 0);

    await tester.tap(find.byTooltip('쪽지 (안 읽음 2)'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    expect(find.byType(SearchRow), findsOneWidget);
    expect(await back(), isTrue);
    expect(find.byType(SearchRow), findsNothing);
    expect(tab(), 3);
    expect(await back(), isTrue);
    expect(tab(), 0);

    // 고르다가 다른 탭으로 갔으면 안 보이는 고르기는 뒤로 가기를 막지 않습니다.
    await tester.tap(find.byTooltip('쪽지 (안 읽음 2)'));
    await tester.pumpAndSettle();
    await pick();
    await tester.tap(find.byTooltip('홈'));
    await tester.pumpAndSettle();
    expect(await back(), isFalse);
  });

  testWidgets('로그인하면 회원 게시판이 바로 나타나고, 로그아웃하면 사라진다', (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/boards': (http.Request req) => [
            {
              'groupName': '커뮤니티',
              'boards': [
                {'code': 'free', 'name': '자유게시판'},
                if (req.headers.containsKey('Authorization'))
                  {'code': 'member', 'name': '회원 게시판'},
              ]
            }
          ]
    }, login: false);
    await show(tester, HomeShell(session: session, initialTab: 1));
    expect(find.text('자유게시판'), findsOneWidget);
    expect(find.text('회원 게시판'), findsNothing);

    await session.login('me', 'pw');
    await tester.pumpAndSettle();
    expect(find.text('회원 게시판'), findsOneWidget);

    await session.logout();
    await tester.pumpAndSettle();
    expect(find.text('회원 게시판'), findsNothing);
  });

  testWidgets('마이페이지에서 로그아웃하면 홈으로 가지 않고 그 자리에 로그인 안내가 나온다', (tester) async {
    phone(tester);
    await show(tester,
        HomeShell(session: await FakeServer().session(), initialTab: 4));
    await tester.tap(find.text('로그아웃'));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 내 글·포인트·계정 정보를 볼 수 있어요.').hitTestable(),
        findsOneWidget);
  });

  testWidgets('다시 받는 동안에는 보던 글이 그대로 있다', (tester) async {
    phone(tester);
    final server = FakeServer();
    final session = await server.session(login: false);
    await show(tester, HomeShell(session: session));
    final answer = Completer<void>();
    server.wait = (req) async {
      if (!req.url.path.contains('/auth/')) await answer.future;
    };
    await session.login('me', 'pw');
    await tester.pump();
    expect(server.asked, contains('GET /api/v1/home'));
    expect(find.text('글 제목 1'), findsOneWidget);
    expect(find.bySemanticsLabel('불러오는 중'), findsNothing);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.text('글 제목 1'), findsOneWidget);
  });
}
