import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:javaboard_app/analytics/screen_analytics.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

/// 진짜 통계 대신 부른 것을 차례로 적습니다.
class _FakeAnalytics implements ScreenAnalytics {
  _FakeAnalytics({this.broken = false});

  final bool broken;
  final calls = <String>[];

  @override
  Future<void> start() async {
    if (broken) throw Exception('구글 서비스가 없는 폰');
    calls.add('start');
  }

  @override
  Future<void> turn({required bool on}) async => calls.add('turn $on');

  @override
  Future<void> show(CountedScreen screen, String title) async =>
      calls.add('${screen.name} $title');
}

/// 보안: 바깥 통계(구글)로는 관리자가 켰을 때 정한 화면만 나갑니다.
void main() {
  const post = '/api/v1/boards/free/articles/1';

  Future<(Session, _FakeAnalytics)> open(
      {bool on = true, Object? postTitle = '글 제목 1'}) async {
    final server = FakeServer();
    final session = await sessionWith({
      'GET /api/v1/app': {'analytics': on, 'attendance': true},
      'GET $post': {
        'article': {'id': 1, 'title': '글 제목 1', 'content': '본문'},
        if (postTitle != null) 'analyticsTitle': postTitle,
      },
    }, server: server);
    final fake = _FakeAnalytics();
    final counts = session.screens = ScreenCounts(session, fake);
    await counts.start();
    return (session, fake);
  }

  const board = BoardItem('free', '자유게시판');
  Widget article(Session session) => ArticleScreen(
      session: session, boardCode: 'free', boardName: '자유게시판', articleId: 1);

  testWidgets('첫 화면, 글 목록, 글 보기만 보내고 알림·쪽지·마이페이지·검색한 말은 보내지 않는다',
      (tester) async {
    final (session, fake) = await open();
    await show(tester, HomeShell(session: session));
    for (final tab in ['게시판', '알림 (안 읽음 2)', '쪽지 (안 읽음 2)', '마이페이지', '홈']) {
      await tester.tap(find.byTooltip(tab).last, warnIfMissed: false);
      await tester.pumpAndSettle();
    }
    expect(fake.calls, ['start', 'turn true', 'home 첫 화면', 'home 첫 화면']);

    fake.calls.clear();
    await show(tester, ArticleListScreen(session: session, board: board));
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '비밀스러운말');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(fake.calls, ['list 자유게시판']);

    fake.calls.clear();
    await show(tester, article(session));
    expect(fake.calls, ['post 글 제목 1']);
  });

  testWidgets('서버가 이름을 주지 않은 글(비밀글)과 한 회원의 글 목록은 보내지 않는다', (tester) async {
    final (session, fake) = await open(postTitle: null);
    await show(tester, article(session));
    await show(
        tester,
        ArticleListScreen(
            session: session,
            board: board,
            author: Author.from(const {'author': '회원1', 'authorKey': 'key1'})));
    expect(fake.calls, ['start', 'turn true']);
  });

  testWidgets('관리자가 끄면 아무 화면도 보내지 않는다', (tester) async {
    final (session, fake) = await open(on: false);
    await show(tester, HomeShell(session: session));
    await show(tester, ArticleListScreen(session: session, board: board));
    await show(tester, article(session));
    expect(fake.calls, ['start', 'turn false']);
  });

  test('서버의 답이 오기 전에는 들고만 있다가, 켜졌으면 보내고 꺼졌으면 버린다', () async {
    for (final on in [true, false]) {
      final answer = Completer<Object>();
      final session = Session(ApiClient(
          baseUrl: 'http://server',
          tokens: MemoryTokenStore(),
          client: MockClient((_) async => json(await answer.future))));
      await session.api.keptSite.keep('app', {'analytics': true});
      final started = session.start();
      await session.recalled;
      final fake = _FakeAnalytics();
      final counts = ScreenCounts(session, fake);
      await counts.start();
      counts.show(CountedScreen.home, '첫 화면');
      await pumpEventQueue();
      expect(fake.calls, ['start'], reason: '지난번 앱 설정의 값은 쓰지 않음');
      answer.complete({'analytics': on});
      await started;
      await pumpEventQueue();
      expect(fake.calls,
          on ? ['start', 'turn true', 'home 첫 화면'] : ['start', 'turn false']);
    }
  });

  test('켜는 값을 주지 않는 예전 서버에서는 꺼져 있다', () async {
    final session = await sessionWith(const {}, login: false);
    expect(session.analytics, isFalse);
  });

  test('통계를 켜지 못해도 앱은 그대로 쓴다', () async {
    final session = await sessionWith({
      'GET /api/v1/app': {'analytics': true}
    }, login: false);
    final fake = _FakeAnalytics(broken: true);
    final counts = ScreenCounts(session, fake);
    await counts.start();
    counts.show(CountedScreen.home, '첫 화면');
    await pumpEventQueue();
    expect(fake.calls, isEmpty);
  });
}
