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

import '../support/fake_server.dart' show json, phone;

Map<String, dynamic> _rules({int? left}) => {
      'snails': 5,
      'minBet': 200,
      'maxBet': 1000,
      'bets': [200, 300, 400],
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

void main() {
  testWidgets('켜진 게임이 있을 때만 게시판 탭에 게임 버튼', (tester) async {
    for (final on in [false, true]) {
      final session = await _session((req) async =>
          req.url.path == '/api/v1/app' ? json({'miniGames': on}) : json([]));
      await session.loadAppInfo();
      await tester.pumpWidget(JavaboardApp(key: UniqueKey(), session: session));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('게시판'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('미니 게임'), on ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('게임 목록은 앱이 화면을 가진 게임만', (tester) async {
    final session = await _session((_) async => json([
          {'key': 'snail', 'name': '달팽이 경주', 'summary': '한 줄'},
          {'key': 'future', 'name': '새 게임', 'summary': '앱에 아직 없음'},
        ]));
    await tester.pumpWidget(MaterialApp(home: GamesScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('달팽이 경주'), findsOneWidget);
    expect(find.text('새 게임'), findsNothing);
  });

  testWidgets('로그인 전에는 규칙과 로그인 버튼만', (tester) async {
    final session = await _session((_) async => json(_rules()));
    await tester.pumpWidget(MaterialApp(home: SnailScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 게임을 할 수 있습니다.'), findsOneWidget);
    expect(find.text('출발'), findsNothing);
    expect(find.textContaining('2.5배'), findsNothing, reason: '물음표 안');
    await tester.tap(find.byTooltip('게임 방법 설명'));
    await tester.pumpAndSettle();
    for (final rule in [
      '1등이면 입력한 포인트의 2.5배를 받아요.',
      '2등이면 입력한 포인트를 그대로 돌려받아요.',
      '3등이면 입력한 포인트의 0.5배를 돌려받아요.',
    ]) {
      expect(find.textContaining(rule), findsOneWidget);
    }
  });

  testWidgets('걸면 서버 순위대로 달리고 결과를 보여 준다', (tester) async {
    Map<String, dynamic>? sent;
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
      if (req.method == 'POST') {
        sent = jsonDecode(req.body) as Map<String, dynamic>;
        return json({
          'pick': 3,
          'bet': 300,
          'order': [3, 1, 5, 2, 4],
          'place': 1,
          'payout': 900,
          'balance': 5600,
          'left': 16,
        });
      }
      return json(_rules(left: 17));
    }, signedIn: true);
    phone(tester, size: const Size(800, 2000));
    await tester.pumpWidget(
        MaterialApp(home: SnailScreen(session: session, random: Random(1))));
    await tester.pumpAndSettle();

    bool picked(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    await tester.tap(find.text('3번').last);
    await tester.pump();
    expect(picked('3번'), isTrue);
    expect(picked('200점'), isTrue, reason: '처음에는 최저');
    await tester.enterText(find.byType(TextField), '250');
    await tester.pump();
    expect(picked('200점'), isFalse, reason: '직접 쓴 포인트');
    await tester.tap(find.text('300점'));
    await tester.pump();
    expect(picked('300점'), isTrue);
    await tester.tap(find.text('출발'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(sent, {'snail': 3, 'bet': 300});
    expect(find.text('달리는 중…'), findsOneWidget);
    expect(find.text('1등'), findsNothing);
    // 1등도 5초는 달립니다. 첫 0.5초에 길의 절반을 가 버리지 않습니다.
    double runner(int lane) =>
        tester.getCenter(find.text('🐌').at(lane - 1)).dx;
    final early = [for (var n = 1; n <= 5; n++) runner(n)];
    await tester.pump(const Duration(milliseconds: 4300));
    expect(find.text('달리는 중…'), findsOneWidget);
    final winner = runner(3);

    await tester.pumpAndSettle();
    expect(winner, lessThan(runner(3)));
    for (final x in early) {
      expect(x, lessThan(runner(3) / 2));
    }
    expect(find.text('1등'), findsOneWidget);
    expect(find.text('5등'), findsOneWidget);
    expect(find.text('3번 달팽이가 1등을 했어요.'), findsOneWidget);
    expect(find.text('300점을 걸어 900점을 받았어요.'), findsOneWidget);
    expect(find.text('남은 판 16'), findsOneWidget);
  });

  for (final still in [false, true]) {
    testWidgets('달팽이가 골라져 있어 출발만 눌러도 되고, 끝나면 다시 고른다(애니메이션을 끈 폰 $still)',
        (tester) async {
      final sent = <int>[];
      final session = await _session((req) async {
        if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
        if (req.method == 'POST') {
          final pick = (jsonDecode(req.body) as Map)['snail'] as int;
          sent.add(pick);
          return json({
            'pick': pick,
            'bet': 200,
            'order': [1, 2, 3, 4, 5],
            'place': pick,
            'payout': 0,
            'balance': 5600,
            'left': 16,
          });
        }
        return json(_rules(left: 17));
      }, signedIn: true);
      phone(tester, size: const Size(800, 2000));
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          FakeAccessibilityFeatures(disableAnimations: still);
      addTearDown(
          tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
      await tester.pumpWidget(
          MaterialApp(home: SnailScreen(session: session, random: Random(1))));
      await tester.pumpAndSettle();
      int picked() {
        final on = [
          for (var n = 1; n <= 5; n++)
            if (tester
                .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, '$n번'))
                .selected)
              n,
        ];
        expect(on, hasLength(1));
        return on.single;
      }

      final shown = <int>[];
      for (var round = 0; round < 6; round++) {
        shown.add(picked());
        await tester.tap(find.text('출발'));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 4800));
        expect(find.text('달리는 중…'), findsOneWidget, reason: '바로 끝나지 않음');
        await tester.pumpAndSettle();
      }
      expect(sent, shown);
      expect(shown.toSet().length, greaterThan(1), reason: '판마다 새로 고름');
    });
  }

  testWidgets('게임 순위: 오늘과 지난주를 바꿔 보고, 경주가 끝나면 다시 읽는다', (tester) async {
    var asked = 0;
    Map<String, dynamic> place(int rank, String name, int score) =>
        {'rank': rank, 'name': name, 'key': null, 'icon': null, 'score': score};
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
      if (req.url.path == '/api/v1/games/snail/ranking') {
        asked++;
        return json({
          'today': [place(1, '커피한잔', asked > 1 ? 1900 : -10)],
          'lastWeek': [place(1, '밤샘코딩', 1234567), place(2, '파란하늘', 0)],
        });
      }
      if (req.method == 'POST') {
        return json({
          'pick': 1,
          'bet': 200,
          'order': [1, 2, 3, 4, 5],
          'place': 1,
          'payout': 500,
          'balance': 5600,
          'left': 2,
        });
      }
      return json(_rules(left: 3));
    }, signedIn: true);
    phone(tester, size: const Size(360, 2000));
    await tester.pumpWidget(
        MaterialApp(home: SnailScreen(session: session, random: Random(1))));
    await tester.pumpAndSettle();
    expect(find.text('게임 순위'), findsOneWidget);
    expect(find.text('-10점'), findsOneWidget);
    await tester.tap(find.text('지난주'));
    await tester.pumpAndSettle();
    expect(find.text('+1,234,567점'), findsOneWidget);
    expect(find.text('0점'), findsOneWidget);
    expect(find.text('커피한잔'), findsNothing);
    await tester.tap(find.text('오늘'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('1번').last);
    await tester.tap(find.text('출발'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(asked, 1, reason: '달리는 동안은 결과를 알려 주지 않음');
    await tester.pumpAndSettle();
    expect(find.text('+1,900점'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('순위가 없는 옛 서버와 로그인 전에는 순위 상자가 없다', (tester) async {
    for (final signedIn in [true, false]) {
      final asked = <String>[];
      final session = await _session((req) async {
        asked.add(req.url.path);
        if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
        if (req.url.path.endsWith('/ranking')) {
          return json({'detail': '없음'}, 404);
        }
        return json(_rules(left: signedIn ? 3 : null));
      }, signedIn: signedIn);
      phone(tester, size: const Size(360, 2000));
      await tester.pumpWidget(
          MaterialApp(home: SnailScreen(key: UniqueKey(), session: session)));
      await tester.pumpAndSettle();
      expect(find.text('게임 순위'), findsNothing);
      expect(find.byTooltip('게임 방법 설명'), findsOneWidget);
      expect(asked.contains('/api/v1/games/snail/ranking'), signedIn);
    }
  });

  testWidgets('서버가 거절하면 그 문구를 보여 준다', (tester) async {
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
      if (req.method == 'POST') {
        return json({'detail': '포인트가 부족합니다.'}, 403);
      }
      return json(_rules(left: 3));
    }, signedIn: true);
    phone(tester, size: const Size(800, 2000));
    await tester.pumpWidget(MaterialApp(home: SnailScreen(session: session)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1번').last);
    await tester.tap(find.text('출발'));
    await tester.pumpAndSettle();
    expect(find.text('포인트가 부족합니다.'), findsOneWidget);
  });

  testWidgets('버튼 값을 보내지 않는 옛 서버에서는 직접 쓴다', (tester) async {
    final session = await _session((req) async {
      if (req.url.path == '/api/v1/me') return json({'nickname': '나'});
      return json(_rules(left: 3)..remove('bets'));
    }, signedIn: true);
    phone(tester, size: const Size(360, 1600));
    await tester.pumpWidget(MaterialApp(home: SnailScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('200점'), findsNothing);
    expect(find.text('200'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
