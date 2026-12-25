import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/account_screen.dart';
import 'package:javaboard_app/screens/ai_apps_screen.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/attendance_screen.dart';
import 'package:javaboard_app/screens/games_screen.dart';
import 'package:javaboard_app/screens/point_gift_screen.dart';
import 'package:javaboard_app/screens/points_screen.dart';
import 'package:javaboard_app/screens/snail_screen.dart';

import '../support/fake_server.dart';
import '../support/main_screens.dart';

/// 서버가 느리거나 인터넷이 끊겼을 때: 답이 오기 전에 화면을 나가거나 다른 일을 해도 괜찮고, 받지 못한
/// 화면은 그 자리에서 다시 받을 수 있어야 합니다.
void main() {
  final screens = <String, Widget Function(Session)>{
    ...mainScreens,
    '계정 정보': (s) => AccountScreen(session: s),
    '포인트': (s) => PointsScreen(session: s),
    '포인트 선물': (s) => PointGiftScreen(session: s),
    '포인트 정책': (s) => PointPolicyScreen(session: s),
    '출석체크': (s) => AttendanceScreen(session: s),
    '미니 게임': (s) => GamesScreen(session: s),
    '달팽이 경주': (s) => SnailScreen(session: s),
    'AI 앱 연결': (s) => AiAppsScreen(api: s.api),
  };
  // 받아야만 보이는 것이 없어 그대로 쓸 수 있는 화면.
  const ready = {
    '글쓰기',
    '로그인',
    '계정 연동',
    '연동할 수 없는 계정',
    '쪽지 쓰기',
    '쪽지 답장',
  };
  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name: 불러오는 중에 나가도 오류가 없다', (tester) async {
      phone(tester);
      final server = FakeServer();
      final session = await server.session();
      final answer = Completer<void>();
      server.wait = (_) => answer.future;
      await tester.pumpWidget(MaterialApp(home: screen(session)));
      await tester.pump();
      await tester.pumpWidget(const SizedBox());
      answer.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });

    testWidgets('$name: 인터넷이 끊기면 알리고, 다시 시도하면 그 자리에서 받는다', (tester) async {
      phone(tester);
      final server = FakeServer();
      final session = await server.session();
      server.wait = (req) => throw http.ClientException('No route', req.url);
      await show(tester, screen(session));
      final retry = find.widgetWithText(OutlinedButton, '다시 시도');
      expect(retry, ready.contains(name) ? findsNothing : findsOneWidget);
      if (ready.contains(name)) return;

      server.wait = null;
      server.asked.clear();
      await tester.tap(retry);
      await tester.pumpAndSettle();
      expect(server.asked, isNotEmpty);
      expect(retry, findsNothing);
      expect(find.textContaining('서버에 연결하지 못했습니다.'), findsNothing);
    });
  }

  testWidgets('글 목록: 불러오는 중에 검색해도 찾고, 늦게 온 목록이 섞이지 않는다', (tester) async {
    phone(tester);
    final server = FakeServer();
    final session = await server.session();
    final list = Completer<void>();
    server.wait = (req) async {
      if (req.url.path.endsWith('/articles') &&
          !req.url.queryParameters.containsKey('q')) {
        await list.future;
      }
    };
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판'))));
    await tester.pump();
    await tester.tap(find.byTooltip('검색'));
    await tester.pump();
    await tester.enterText(find.byType(TextField), '자바보드');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(find.text('찾은 글 자바보드'), findsOneWidget);
    list.complete();
    await tester.pumpAndSettle();
    expect(find.text('찾은 글 자바보드'), findsOneWidget);
    expect(find.text('글 제목 1'), findsNothing);
  });
}
