import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/giveaway/giveaway_stamp.dart';
import 'package:javaboard_app/giveaway/giveaway_panel.dart';
import 'package:javaboard_app/giveaway/giveaway_table.dart';
import 'package:javaboard_app/giveaway/ladder_board.dart';
import 'package:javaboard_app/giveaway/winner_table.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/auth_image.dart';

Map<String, dynamic> _giveaway({int applicants = 3, bool applied = false}) => {
      'methodLabel': '랜덤',
      'stateLabel': '신청 중',
      'winners': 1,
      'applicants': applicants,
      'costPoints': 500,
      'loserFee': 50,
      'costText': '당첨되면 500점, 안 되면 50점',
      'confirmation': '추첨에 신청할까요? 당첨되면 500점, 안 되면 50점이 빠집니다.',
      'endsAt': '2026-12-31 18:00',
      'canApply': !applied,
      'canWithdraw': applied,
      'applied': applied,
    };

void main() {
  final sent = <String>[];
  var refuse = false;
  var reloads = 0;
  final api = ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async {
        sent.add(
            '${req.url.path}${req.url.hasQuery ? '?${req.url.query}' : ''}');
        if (refuse) {
          return http.Response.bytes(
              utf8.encode(jsonEncode({'detail': '다른 회원이 먼저 고른 자리입니다.'})), 400);
        }
        return http.Response.bytes(
            utf8.encode(jsonEncode({
              'message': '추첨에 신청했습니다.',
              'state': _giveaway(applicants: 4, applied: true)
            })),
            200);
      }));

  Future<void> show(WidgetTester tester, Map<String, dynamic> giveaway,
          {bool besideIcon = false}) =>
      tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SingleChildScrollView(
                  child: GiveawayPanel(
                      api: api,
                      articlePath: '/a/7',
                      giveaway: giveaway,
                      besideIcon: besideIcon,
                      onReload: () => reloads++)))));

  setUp(() {
    sent.clear();
    refuse = false;
    reloads = 0;
  });

  testWidgets('신청 조건을 한 줄씩, 모자란 것을 표시하고 신청을 막는다', (tester) async {
    Map<String, dynamic> check(String label, bool? met, String? mine) =>
        {'label': label, 'need': '1개 이상', 'met': met, 'mine': mine};
    final giveaway = _giveaway()
      ..['checks'] = [check('게시글', true, '12개'), check('댓글', false, '0개')]
      ..['canApply'] = false
      ..['short'] = true;
    await show(tester, giveaway);
    expect(find.text('1개 이상'), findsNWidgets(2));
    expect(find.text('나는 12개'), findsOneWidget);
    expect(find.text('나는 0개'), findsOneWidget);
    expect(find.byIcon(Icons.close), findsOneWidget);
    await tester.tap(find.text('조건이 모자랍니다'));
    expect(sent, isEmpty);

    // 비회원·글쓴이에게는 조건만.
    await show(tester, _giveaway()..['checks'] = [check('댓글', null, null)]);
    expect(find.text('1개 이상'), findsOneWidget);
    expect(find.textContaining('나는'), findsNothing);
  });

  testWidgets('당첨될 때와 안 될 때 빠지는 포인트를 웹과 같은 말로 알리고 묻는다', (tester) async {
    await show(tester, _giveaway());
    expect(find.text('당첨되면 500점, 안 되면 50점'), findsOneWidget);

    await tester.tap(find.text('신청').last);
    await tester.pumpAndSettle();
    expect(find.text('추첨에 신청할까요? 당첨되면 500점, 안 되면 50점이 빠집니다.'), findsOneWidget);
    expect(sent, isEmpty, reason: '확인하기 전에는 보내지 않음');

    await tester.tap(find.text('신청').last);
    await tester.pumpAndSettle();
    expect(sent, ['/a/7/giveaway/apply']);
    expect(find.text('신청 취소'), findsOneWidget);
    expect(find.text('신청 완료!'), findsOneWidget);
  });

  Map<String, dynamic> firstCome(int winners, List<String> names) => {
        ..._giveaway(applicants: names.length),
        'methodLabel': '선착순',
        'winners': winners,
        'costText': '신청할 때 500점',
        'confirmation': '신청할까요? 닉네임이 바로 보입니다.',
        'places': [
          for (final name in names) {'name': name, 'mine': name == '가람'},
        ],
      };

  testWidgets('선착순은 신청한 순서대로 번호 자리에 닉네임이 바로 보이고, 보인다는 것을 먼저 묻는다',
      (tester) async {
    await show(tester, firstCome(3, ['나무', '가람']));
    expect(find.text('추첨 선착순 3명'), findsOneWidget);
    expect(find.text('신청할 때 500점'), findsOneWidget);
    expect(find.bySemanticsLabel('1번 자리, 나무'), findsOneWidget);
    expect(find.bySemanticsLabel('2번 자리, 가람, 내 자리'), findsOneWidget);
    expect(find.bySemanticsLabel('3번 자리'), findsOneWidget);
    await tester.tap(find.text('신청').last);
    await tester.pumpAndSettle();
    expect(find.text('신청할까요? 닉네임이 바로 보입니다.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('선착순 자리가 스물을 넘으면 나머지는 눌러서 본다', (tester) async {
    await show(tester, firstCome(30, [for (var i = 1; i <= 22; i++) '회원$i']));
    expect(find.text('회원20'), findsOneWidget);
    expect(find.text('회원21'), findsNothing);
    await tester.tap(find.text('나머지 10자리 보기 (신청 2명)'));
    await tester.pumpAndSettle();
    expect(find.text('회원22'), findsOneWidget);
  });

  const icon = '/level-icons/a.png';
  List<String> icons(WidgetTester tester) => [
        for (final image in tester.widgetList<Image>(find.byType(Image)))
          (image.image as ServerPicture).url
      ];

  testWidgets('당첨자는 표에 아이콘으로 보이고, 당첨된 본인에게 알리는 말은 표 밖에 있다', (tester) async {
    final drawn = _giveaway()
      ..['canApply'] = false
      ..['won'] = true
      ..['winnerList'] = [
        {'name': '나무', 'icon': icon},
        {'name': '가람', 'icon': null},
      ];
    await show(tester, drawn);
    expect(icons(tester), [icon]);
    expect(find.text('나무'), findsNothing);
    expect(find.text('가람'), findsOneWidget);
    final note = find.textContaining('당첨되었습니다!');
    expect(
        tester.getTopLeft(note).dy,
        greaterThanOrEqualTo(
            tester.getBottomLeft(find.byType(WinnerTable)).dy));

    await show(tester, drawn, besideIcon: true);
    expect(icons(tester), [icon]);
    expect(find.text('나무'), findsOneWidget, reason: '장터는 닉네임도 함께');
  });

  testWidgets('당첨자가 스물을 넘으면 나머지는 눌러서 본다', (tester) async {
    await show(
        tester,
        _giveaway()
          ..['winnerList'] = [
            for (var i = 1; i <= 23; i++) {'name': '회원$i'}
          ]);
    expect(find.text('회원20'), findsOneWidget);
    expect(find.text('회원21'), findsNothing);
    await tester.tap(find.text('나머지 3명 보기'));
    await tester.pumpAndSettle();
    expect(find.text('회원23'), findsOneWidget);
  });

  testWidgets('선착순 자리도 아이콘으로 보이고, 장터의 좁은 자리에는 닉네임만', (tester) async {
    final giveaway = firstCome(2, ['나무', '가람']);
    (giveaway['places'] as List<Map<String, Object>>).first['icon'] = icon;
    await show(tester, giveaway);
    expect(icons(tester), [icon]);
    expect(find.bySemanticsLabel('1번 자리, 나무'), findsOneWidget);
    await show(tester, giveaway, besideIcon: true);
    expect(icons(tester), isEmpty);
    expect(find.text('나무'), findsOneWidget);
  });

  testWidgets('글을 다시 불러오면 새 신청 수를 보인다', (tester) async {
    await show(tester, _giveaway());
    expect(find.text('3명'), findsOneWidget);
    await show(tester, _giveaway(applicants: 9));
    expect(find.text('9명'), findsOneWidget);
  });

  Map<String, dynamic> ladder({bool drawn = true, String state = 'OPEN'}) => {
        ..._giveaway(applied: true),
        'state': drawn ? 'DRAWN' : state,
        'canWithdraw': !drawn && state == 'OPEN',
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
          'seats': [
            {'lane': 0, 'name': '가람', 'mine': true},
            {'lane': 2, 'name': '나무', 'mine': false},
          ],
        },
      };

  /// 아직 신청하지 않은 회원이 보는 사다리: 3번만 찼습니다.
  Map<String, dynamic> freeLadder() {
    final giveaway = ladder(drawn: false);
    (giveaway['ladder'] as Map)['seats'] = [
      {'lane': 2, 'name': '나무', 'mine': false}
    ];
    return {
      ...giveaway,
      'costPoints': 0,
      'costText': null,
      'confirmation': null,
      'applied': false,
      'canApply': true,
      'canWithdraw': false
    };
  }

  test('사다리: 가로대를 만날 때마다 건너가고, 닿은 곳이 서버가 정한 결과와 같다', () {
    final drawn = Ladder.from(ladder()['ladder'] as Map<String, dynamic>);
    expect(drawn.way(0), [(0, -1), (0, 0), (1, 0), (1, 1), (2, 1), (2, 3)]);
    for (final entry in drawn.entries) {
      expect(drawn.way(entry.lane).last.$1, entry.result);
    }
  });

  testWidgets('사다리: 시작 자리와 결과에도 아이콘으로 보인다', (tester) async {
    final giveaway = ladder();
    for (final part in ['seats', 'lanes']) {
      ((giveaway['ladder'] as Map)[part] as List).last['icon'] = icon;
    }
    await show(tester, giveaway);
    await tester.pumpAndSettle();
    expect(icons(tester), [icon, icon]);
  });

  testWidgets('사다리: 빈 시작 자리를 골라 그 번호로 신청한다', (tester) async {
    await show(tester, freeLadder());
    expect(find.text('나무'), findsOneWidget);
    expect(find.text('커피'), findsOneWidget);
    expect(find.text('?'), findsOneWidget);

    await tester.tap(find.text('자리를 고르세요'));
    await tester.pump();
    expect(sent, isEmpty);

    // 찬 자리는 고를 수 없습니다.
    await tester.tap(find.text('3'));
    await tester.pump();
    expect(find.text('3번으로 신청'), findsNothing);

    await tester.tap(find.text('2'));
    await tester.pump();
    expect(
        tester.getSemantics(find.bySemanticsLabel('2번 자리')),
        isSemantics(
            isChecked: true,
            isInMutuallyExclusiveGroup: true,
            hasTapAction: true));
    await tester.tap(find.text('2번으로 신청'));
    await tester.pumpAndSettle();
    expect(sent, ['/a/7/giveaway/apply?lane=1']);
  });

  testWidgets('사다리: 고른 자리를 다른 회원이 먼저 차지했으면 알리고 다시 받는다', (tester) async {
    refuse = true;
    await show(tester, freeLadder());
    await tester.tap(find.text('1'));
    await tester.pump();
    await tester.tap(find.text('1번으로 신청'));
    await tester.pumpAndSettle();
    expect(reloads, 1);

    final taken = freeLadder();
    (taken['ladder'] as Map)['seats'] = [
      {'lane': 0, 'name': '다온', 'mine': false}
    ];
    await show(tester, taken);
    expect(find.text('자리를 고르세요'), findsOneWidget, reason: '차지된 자리는 고른 것에서 빠짐');
  });

  testWidgets('취소한 추첨은 내용을 그대로 두고 위에 취소 도장을 찍는다', (tester) async {
    await show(tester, ladder(drawn: false, state: 'CANCELED'));
    expect(find.byType(GiveawayStamp), findsOneWidget);
    for (final kept in ['가람', '나무', '커피']) {
      expect(find.text(kept), findsOneWidget);
    }
    expect(find.text('?'), findsNothing);
    expect(find.byType(OutlinedButton), findsNothing);
    expect(
        (tester.getCenter(find.byType(GiveawayStamp)).dy -
                tester.getCenter(find.byKey(const ValueKey('cover'))).dy)
            .abs(),
        lessThan(2),
        reason: '도장은 가린 자리 한가운데');
    expect(
        (tester.getCenter(find.byType(GiveawayStamp)).dx -
                tester.getCenter(find.byKey(const ValueKey('cover'))).dx)
            .abs(),
        lessThan(2));
    final cover = tester.getRect(find.byKey(const ValueKey('cover')));
    expect(cover.width, lessThan(3 * 110 + 1), reason: '사다리는 줄 수만큼만 넓음');
    expect(cover.left, lessThan(40), reason: '왼쪽 맞춤');

    await show(tester, {
      ..._giveaway(applied: true),
      'state': 'CANCELED',
      'canWithdraw': false
    });
    expect(find.byType(GiveawayStamp), findsOneWidget);
    expect(find.text('신청 완료!'), findsNothing, reason: '취소 도장만');
  });

  testWidgets('사다리: 추첨 전에는 자리와 결과만, 뒤에는 사다리와 사람마다의 결과', (tester) async {
    await show(tester, ladder(drawn: false));
    expect(find.text('가람'), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('1번 자리, 가람, 내 자리')), findsOneWidget);
    expect(find.text('신청 취소'), findsOneWidget);
    expect(find.textContaining('내 결과'), findsNothing);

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

  testWidgets('사다리: 애니메이션을 끈 폰에서도 내려가는 모습이 보인다', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await show(tester, ladder());
    await tester.pumpAndSettle();
    await tester.tap(find.text('나무: 커피'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.hasRunningAnimations, isTrue, reason: '바로 끝나지 않음');
    await tester.pumpAndSettle();
    expect(find.text('내 결과: 도넛'), findsOneWidget);
  });

  testWidgets('추첨을 두른 상자가 없고, 표와 자리와 버튼의 오른쪽 끝이 같다(넓은 화면은 정해진 폭까지)',
      (tester) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    for (final (screen, width) in [(360.0, 360.0), (800.0, 352.0)]) {
      tester.view.physicalSize = Size(screen, 1200);
      await show(tester, ladder());
      final parts = [
        for (final part in [
          find.byType(GiveawayTable).first,
          find.byType(LadderBoard),
        ])
          tester.getRect(part)
      ];
      for (final part in parts) {
        expect(part.left, 0);
        expect(part.right, width);
      }
      expect(tester.takeException(), isNull);
    }
  });
}
