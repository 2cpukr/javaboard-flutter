import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/giveaway/giveaway_panel.dart';
import 'package:javaboard_app/giveaway/ladder_board.dart';
import 'package:javaboard_app/javaboard_app.dart';

Map<String, dynamic> _giveaway({int applicants = 3, bool applied = false}) => {
      'methodLabel': '랜덤',
      'stateLabel': '신청 중',
      'winners': 1,
      'applicants': applicants,
      'costPoints': 500,
      'loserFee': 50,
      'canApply': !applied,
      'canWithdraw': applied,
      'applied': applied,
    };

void main() {
  final sent = <String>[];
  final api = ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async {
        sent.add(req.url.path);
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'message': '추첨에 신청했습니다.',
              'state': _giveaway(applicants: 4, applied: true)
            })),
            200);
      }));

  Future<void> show(WidgetTester tester, Map<String, dynamic> giveaway) =>
      tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: GiveawayPanel(
                  api: api, articlePath: '/a/7', giveaway: giveaway))));

  setUp(sent.clear);

  testWidgets('당첨될 때와 안 될 때 빠지는 포인트를 웹과 같은 말로 알리고 묻는다', (tester) async {
    await show(tester, _giveaway());
    expect(find.text('당첨 시 500점 차감, 미당첨 시 50점'), findsOneWidget);

    await tester.tap(find.text('신청'));
    await tester.pumpAndSettle();
    expect(find.text('추첨에 신청할까요? 당첨되면 500점, 안 되면 50점이 빠집니다.'), findsOneWidget);
    expect(sent, isEmpty, reason: '확인하기 전에는 보내지 않음');

    await tester.tap(find.text('신청').last);
    await tester.pumpAndSettle();
    expect(sent, ['/a/7/giveaway/apply']);
    expect(find.text('신청 취소'), findsOneWidget);
  });

  testWidgets('선착순은 당첨자만 내므로 안 될 때의 말이 없다', (tester) async {
    await show(tester, {..._giveaway(), 'methodLabel': '선착순', 'loserFee': 0});
    expect(find.text('당첨 시 500점 차감'), findsOneWidget);
    await tester.tap(find.text('신청'));
    await tester.pumpAndSettle();
    expect(find.text('추첨에 신청할까요? 당첨되면 500점이 빠집니다.'), findsOneWidget);
  });

  testWidgets('글을 다시 불러오면 새 신청 수를 보인다', (tester) async {
    await show(tester, _giveaway());
    expect(find.textContaining('신청 3명'), findsOneWidget);
    await show(tester, _giveaway(applicants: 9));
    expect(find.textContaining('신청 9명'), findsOneWidget);
  });

  Map<String, dynamic> ladder({bool drawn = true}) => {
        ..._giveaway(applied: true),
        'canWithdraw': !drawn,
        'methodLabel': '사다리',
        'ladder': {
          'results': ['커피', '꽝', '도넛'],
          'rows': 3,
          'rungs': drawn ? '0:0;1:1;2:0' : null,
          'lanes': [
            if (drawn) ...[
              {'lane': 0, 'result': 2, 'name': '가람', 'mine': true},
              {'lane': 2, 'result': 0, 'name': '나무'},
            ]
          ],
        },
      };

  test('사다리: 가로대를 만날 때마다 건너가고, 닿은 곳이 서버가 정한 결과와 같다', () {
    final drawn = Ladder.from(ladder()['ladder'] as Map<String, dynamic>);
    expect(drawn.way(0), [(0, -1), (0, 0), (1, 0), (1, 1), (2, 1), (2, 3)]);
    for (final entry in drawn.entries) {
      expect(drawn.way(entry.lane).last.$1, entry.result);
    }
  });

  testWidgets('사다리: 추첨 전에는 결과 칸만, 뒤에는 사다리와 사람마다의 결과', (tester) async {
    await show(tester, ladder(drawn: false));
    expect(find.text('결과: 커피, 꽝, 도넛'), findsOneWidget);
    expect(find.text('추첨에 신청했습니다.'), findsOneWidget);
    expect(find.byType(LadderBoard), findsNothing);

    await show(tester, ladder());
    await tester.pumpAndSettle();
    expect(find.text('내 결과: 도넛'), findsOneWidget);
    expect(find.text('나무: 커피'), findsOneWidget);
    expect(find.textContaining('축하합니다'), findsNothing);

    // 이름을 누르면 그 길을 다시 내려갑니다.
    await tester.tap(find.text('나무: 커피'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.hasRunningAnimations, isTrue);
    await tester.pumpAndSettle();
  });

  testWidgets('사다리: 움직임을 줄인 폰에서는 바로 다 그린다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await show(tester, ladder());
    expect(tester.hasRunningAnimations, isFalse);
    expect(find.text('내 결과: 도넛'), findsOneWidget);
  });
}
