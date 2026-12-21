import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/account_screen.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/attendance_screen.dart';
import 'package:javaboard_app/screens/blocks_screen.dart';
import 'package:javaboard_app/screens/my_profile_screen.dart';
import 'package:javaboard_app/screens/notifications_screen.dart';
import 'package:javaboard_app/screens/point_gift_screen.dart';
import 'package:javaboard_app/screens/points_screen.dart';
import 'package:javaboard_app/screens/sign_in_history_screen.dart';
import 'package:javaboard_app/screens/snail_screen.dart';

import '../support/fake_server.dart';
import '../support/main_screens.dart';

/// 서버가 느릴 때: 답이 오기 전에 화면을 나가거나 다른 일을 해도 괜찮아야 합니다.
void main() {
  final screens = <String, Widget Function(Session)>{
    ...mainScreens,
    '알림': (s) => NotificationsScreen(session: s),
    '내 프로필': (s) => MyProfileScreen(session: s),
    '계정 정보': (s) => AccountScreen(session: s),
    '로그인 기록': (s) => SignInHistoryScreen(api: s.api),
    '포인트': (s) => PointsScreen(session: s),
    '포인트 선물': (s) => PointGiftScreen(session: s),
    '차단한 회원': (s) => BlocksScreen(session: s),
    '출석체크': (s) => AttendanceScreen(session: s),
    '달팽이 경주': (s) => SnailScreen(session: s),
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
