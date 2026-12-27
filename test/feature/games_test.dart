import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/minigame/games_screen.dart';
import 'package:javaboard_app/minigame/snail_screen.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

Map<String, dynamic> _rules({int? left}) => {
      'snails': 5,
      'minBet': 200,
      'maxBet': 1000,
      'firstTimes': 2.5,
      'secondTimes': 1,
      'thirdTimes': 0.5,
      'dailyPlays': 20,
      'pointsOn': true,
      'left': left,
    };

Future<Session> _session(Future<http.Response> Function(http.Request) handler,
    {bool signedIn = false}) async {
  final tokens = MemoryTokenStore();
  if (signedIn) {
    await tokens.save({'accessToken': 'a', 'refreshToken': 'r'});
  }
  final session = Session(ApiClient(
      baseUrl: 'http://server', client: MockClient(handler), tokens: tokens));
  if (signedIn) await session.restore();
  return session;
}

/// 달팽이 화면 전체가 한 화면에 들어오게.
void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 2000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('켜진 게임이 있을 때만 첫 화면에 게임 버튼', (tester) async {
    for (final on in [false, true]) {
      final session = await _session((req) async =>
          req.url.path == '/api/v1/app' ? _json({'miniGames': on}) : _json([]));
      await session.loadAppInfo();
      await tester.pumpWidget(JavaboardApp(key: UniqueKey(), session: session));
      await tester.pumpAndSettle();
      expect(find.byTooltip('미니 게임'), on ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('게임 목록은 앱이 화면을 가진 게임만', (tester) async {
    final session = await _session((_) async => _json([
          {'key': 'snail', 'name': '달팽이 경주', 'summary': '한 줄'},
          {'key': 'future', 'name': '새 게임', 'summary': '앱에 아직 없음'},
        ]));
    await tester.pumpWidget(MaterialApp(home: GamesScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('달팽이 경주'), findsOneWidget);
    expect(find.text('새 게임'), findsNothing);
  });

  testWidgets('로그인 전에는 규칙과 로그인 버튼만', (tester) async {
    final session = await _session((_) async => _json(_rules()));
    await tester.pumpWidget(MaterialApp(home: SnailScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 게임을 할 수 있습니다.'), findsOneWidget);
    expect(find.text('걸고 출발'), findsNothing);
    expect(find.text('• 1등이면 건 포인트의 2.5배를 받아요.'), findsOneWidget);
    expect(find.text('• 2등이면 건 포인트를 그대로 돌려받아요.'), findsOneWidget);
    expect(find.text('• 3등이면 건 포인트의 0.5배를 돌려받아요.'), findsOneWidget);
  });

  testWidgets('걸면 서버 순위대로 달리고 결과를 보여 준다', (tester) async {
    Map<String, dynamic>? sent;
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return _json({'nickname': '나'});
      if (req.method == 'POST') {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return _json({
          'pick': 3,
          'bet': 300,
          'order': [3, 1, 5, 2, 4],
          'place': 1,
          'payout': 900,
          'balance': 5600,
          'left': 16,
        });
      }
      return _json(_rules(left: 17));
    }, signedIn: true);
    _tall(tester);
    await tester.pumpWidget(
        MaterialApp(home: SnailScreen(session: session, random: Random(1))));
    await tester.pumpAndSettle();

    await tester.tap(find.text('걸고 출발'));
    await tester.pump();
    expect(find.text('달팽이를 고르세요.'), findsOneWidget);

    await tester.tap(find.text('3번').last);
    await tester.enterText(find.byType(TextField), '300');
    await tester.tap(find.text('걸고 출발'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(sent, {'snail': 3, 'bet': 300});
    expect(find.text('달리는 중…'), findsOneWidget);
    expect(find.text('1등'), findsNothing);

    await tester.pumpAndSettle();
    expect(find.text('1등'), findsOneWidget);
    expect(find.text('5등'), findsOneWidget);
    expect(find.text('3번 달팽이가 1등을 했어요.'), findsOneWidget);
    expect(find.text('300점을 걸어 900점을 받았어요.'), findsOneWidget);
    expect(find.text('오늘 남은 판 16판 (하루 20판)'), findsOneWidget);
  });

  testWidgets('서버가 거절하면 그 문구를 보여 준다', (tester) async {
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return _json({'nickname': '나'});
      if (req.method == 'POST') {
        return _json({'detail': '포인트가 부족합니다.'}, 403);
      }
      return _json(_rules(left: 3));
    }, signedIn: true);
    _tall(tester);
    await tester.pumpWidget(MaterialApp(home: SnailScreen(session: session)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1번').last);
    await tester.tap(find.text('걸고 출발'));
    await tester.pumpAndSettle();
    expect(find.text('포인트가 부족합니다.'), findsOneWidget);
  });
}
