import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/giveaway/giveaway_form_screen.dart';
import 'package:javaboard_app/giveaway/giveaway_panel.dart';
import 'package:javaboard_app/poll/poll_form_screen.dart';
import 'package:javaboard_app/poll/poll_panel.dart';
import 'package:javaboard_app/widgets/form_parts.dart';

/// 기능: 글에 투표·추첨을 넣고, 고치고, 마감하고, 지우고, 취소합니다.
void main() {
  late List<(String, Object?)> sent;
  late Map<String, http.Response Function()> answers;
  late ApiClient api;

  http.Response json(Object body, [int status = 200]) =>
      http.Response(jsonEncode(body), status,
          headers: {'content-type': 'application/json; charset=utf-8'});

  setUp(() {
    sent = [];
    answers = {};
    api = ApiClient(
        baseUrl: 'http://test',
        tokens: MemoryTokenStore(),
        client: MockClient((request) async {
          final name = '${request.method} ${request.url.path}';
          sent.add(
              (name, request.body.isEmpty ? null : jsonDecode(request.body)));
          return answers[name]?.call() ?? json({'detail': '없음'}, 404);
        }));
  });

  Future<Map<String, dynamic>? Function()> open(WidgetTester tester,
      Future<Map<String, dynamic>?> Function(BuildContext context) show) async {
    tester.view.physicalSize = const Size(1200, 6000);
    addTearDown(tester.view.reset);
    Map<String, dynamic>? done;
    await tester.pumpWidget(MaterialApp(
        home: Builder(
            builder: (context) => TextButton(
                onPressed: () async => done = await show(context),
                child: const Text('열기')))));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    return () => done;
  }

  void setTime(WidgetTester tester, String label, String value) => tester
      .widget<DateTimeField>(
          find.byWidgetPredicate((w) => w is DateTimeField && w.label == label))
      .controller
      .text = value;

  testWidgets('투표를 넣는다: 빈 칸은 빼고 값만 돌려주고 보내지 않는다', (tester) async {
    final done =
        await open(tester, (context) => PollFormScreen.fill(context, null));

    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    expect(find.text('투표 제목을 입력해 주세요.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '점심은?');
    await tester.enterText(find.byType(TextField).at(1), '김밥');
    await tester.enterText(find.byType(TextField).at(2), '국수');
    await tester.tap(find.text('항목 더하기'));
    await tester.pumpAndSettle();
    setTime(tester, '마감 일시', '2030-01-02T18:30');
    await tester.tap(find.text('여러 개 선택'));
    await tester.tap(find.text('마감 후 공개'));
    await tester.pumpAndSettle();
    expect(find.text('2030-01-02 18:30'), findsOneWidget);
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();

    expect(done(), {
      'title': '점심은?',
      'startsAt': '',
      'endsAt': '2030-01-02T18:30',
      'options': ['김밥', '국수'],
      'multiple': true,
      'maxChoices': 2,
      'resultVisibility': 'AFTER_CLOSE',
    });
    expect(sent, isEmpty);

    // 다시 열면 넣은 값이 그대로 있습니다.
    final again =
        await open(tester, (context) => PollFormScreen.fill(context, done()));
    expect(find.text('점심은?'), findsOneWidget);
    expect(find.text('국수'), findsOneWidget);
    expect(find.text('최대'), findsOneWidget);
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    expect(again()?['options'], ['김밥', '국수']);
    expect(again()?['resultVisibility'], 'AFTER_CLOSE');
  });

  testWidgets('참여한 회원이 있는 투표는 마감 일시만 고친다', (tester) async {
    answers['GET /a/7/poll/form'] = () => json({
          'locked': true,
          'form': {
            'title': '점심은?',
            'startsAt': '2030-01-01T10:00',
            'endsAt': '2030-01-02T18:30',
            'options': ['김밥', '국수'],
            'multiple': false,
            'maxChoices': null,
            'resultVisibility': 'ALWAYS',
          }
        });
    answers['PUT /a/7/poll'] = () => json({'message': '바꿨습니다.'});
    await open(tester, (context) => PollFormScreen.edit(context, api, '/a/7'));
    expect(find.textContaining('마감 일시만 바꿀 수 있습니다.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    setTime(tester, '마감 일시', '2030-01-03T18:30');
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect((sent.last.$2 as Map)['endsAt'], '2030-01-03T18:30');
  });

  const limits = {
    'maxWinners': 100,
    'minLanes': 2,
    'maxLanes': 10,
    'pointsOn': true,
    'feePercent': 10,
    'maxCost': 1000
  };

  testWidgets('사다리를 넣는다: 인원보다 적게 적으면 나머지는 꽝, 값만 돌려주고 보내지 않는다', (tester) async {
    answers['GET /b/giveaway/limits'] = () => json(limits);
    final done = await open(
        tester, (context) => GiveawayFormScreen.fill(context, api, '/b'));
    expect(find.text('추첨 넣기'), findsOneWidget);
    await tester.tap(find.text('사다리'));
    await tester.pumpAndSettle();
    expect(find.text('차감 포인트'), findsNothing);

    Future<void> refused(String why) async {
      await tester.tap(find.text('넣기'));
      await tester.pumpAndSettle();
      expect(find.text(why), findsWidgets);
      expect(done(), isNull);
    }

    await refused('결과를 하나 이상 입력해 주세요.');
    final results = find.byType(TextField).at(1);
    await tester.enterText(results, '커피\n\n 치킨 ');
    await tester.pump();
    expect(find.textContaining('보다 많습니다.'), findsNothing);
    await tester.enterText(find.byType(TextField).first, '11');
    await refused('인원은 2~10명입니다.');
    await tester.enterText(results, '커피\n치킨\n도넛');
    await tester.enterText(find.byType(TextField).first, '2');
    await refused('결과가 3개로 인원 2명보다 많습니다.');
    await tester.enterText(find.byType(TextField).first, '4');
    setTime(tester, '끝나는 일시', '2030-01-02T18:30');
    // 신청 조건은 채워져 있고, 빈 칸은 조건이 아닙니다.
    Finder condition(String about) => find.descendant(
        of: find.bySemanticsLabel(about), matching: find.byType(TextField));
    String filled(String about) =>
        tester.widget<TextField>(condition(about)).controller!.text;
    const abouts = ['가입한 지 며칠 이상', '포인트 얼마 이상', '게시글 몇 개 이상', '댓글 몇 개 이상'];
    expect([for (final about in abouts) filled(about)], ['7', '1', '1', '1']);
    for (final about in abouts) {
      await tester.enterText(condition(about), '');
    }
    await refused('신청 조건을 하나 이상 넣어 주세요.');
    await tester.enterText(condition('가입한 지 며칠 이상'), '30');
    await tester.enterText(condition('댓글 몇 개 이상'), '1');
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    expect(done(), {
      'method': 'LADDER',
      'winners': 4,
      'ladderResults': '커피\n치킨\n도넛',
      'startsAt': '',
      'endsAt': '2030-01-02T18:30',
      'costPoints': 0,
      'minJoinDays': 30,
      'minComments': 1,
    });
    expect(sent.map((s) => s.$1), ['GET /b/giveaway/limits']);
  });

  testWidgets('새 추첨: 선착순과 랜덤은 저마다의 값으로 시작하고, 고친 값은 탭을 바꿔도 남는다', (tester) async {
    answers['GET /b/giveaway/limits'] = () => json(limits);
    await open(
        tester, (context) => GiveawayFormScreen.fill(context, api, '/b'));
    Finder field(String about) => find.descendant(
        of: find.bySemanticsLabel(about), matching: find.byType(TextField));
    List<String> values() => [
          for (final about in ['인원 (필수)', '차감 포인트'])
            tester.widget<TextField>(field(about)).controller!.text
        ];
    Future<void> tab(String name) async {
      await tester.tap(find.text(name));
      await tester.pumpAndSettle();
    }

    expect(values(), ['2', '10']);
    final ends = DateTime.parse(tester
        .widgetList<DateTimeField>(find.byType(DateTimeField))
        .last
        .controller
        .text);
    expect(ends.minute, 0);
    expect(ends.difference(DateTime.now()).inHours, inInclusiveRange(166, 170));
    await tab('랜덤');
    expect(values(), ['1', '0']);
    await tab('사다리');
    await tab('선착순');
    expect(values(), ['2', '10']);
    await tester.enterText(field('차감 포인트'), '30');
    await tab('랜덤');
    expect(values(), ['1', '30']);
    await tab('선착순');
    expect(values(), ['2', '30']);
  });

  testWidgets('추첨 미리보기: 모자란 칸을 알리고, 다 채우면 글에서 보일 상자를 보낸 것 없이 보인다',
      (tester) async {
    answers['GET /b/giveaway/limits'] = () => json({
          'maxWinners': 100,
          'minLanes': 2,
          'maxLanes': 10,
          'pointsOn': true,
          'feePercent': 20,
          'maxCost': 10000,
        });
    await open(
        tester, (context) => GiveawayFormScreen.fill(context, api, '/b'));
    await tester.tap(find.text('사다리'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('미리보기'));
    await tester.pumpAndSettle();
    expect(find.text('결과를 하나 이상 입력해 주세요.'), findsOneWidget);
    expect(find.byType(GiveawayPanel), findsNothing);

    await tester.tap(find.text('랜덤'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find
            .descendant(
                of: find.bySemanticsLabel(RegExp('^차감 포인트')),
                matching: find.byType(TextField))
            .first,
        '100');
    sent.clear();
    await tester.tap(find.text('미리보기'));
    await tester.pumpAndSettle();
    expect(find.text('추첨 랜덤 1명'), findsOneWidget);
    expect(find.text('당첨되면 100점, 안 되면 20점'), findsOneWidget);
    expect(find.text('7일 이상'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '신청'),
        warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('추첨 넣기'), findsOneWidget);
  });

  testWidgets('올린 추첨을 고친다: 지금 값으로 열고, 그사이 바뀐 것을 알 표시를 함께 보낸다', (tester) async {
    answers['GET /b/giveaway/limits'] = () => json(limits);
    answers['GET /a/7/giveaway/form'] = () => json({
          'method': 'RANDOM',
          'winners': 3,
          'startsAt': '2030-01-01T10:00',
          'endsAt': '2030-01-02T18:30',
          'costPoints': 100,
          'ladderResults': null,
          'minJoinDays': null,
          'minPoints': null,
          'minArticles': 2,
          'minComments': null,
          'shown': 'abc',
        });
    answers['PUT /a/7/giveaway'] = () => json({'message': '추첨을 수정했습니다.'});
    final done = await open(tester,
        (context) => GiveawayFormScreen.edit(context, api, '/b', '/a/7'));
    expect(find.text('추첨 수정'), findsOneWidget);
    // 설명은 물음표를 눌러야 보입니다.
    expect(find.textContaining('10%를 내고'), findsNothing);
    await tester.tap(find.byTooltip('차감 포인트 설명'));
    await tester.pumpAndSettle();
    expect(find.textContaining('10%를 내고'), findsOneWidget);
    await tester.tap(find.byTooltip('차감 포인트 설명'));
    await tester.pumpAndSettle();
    // 사다리 탭에는 사다리의 칸만, 돌아오면 전의 값 그대로.
    await tester.tap(find.text('사다리'));
    await tester.pumpAndSettle();
    expect(find.text('결과', findRichText: true), findsWidgets);
    expect(find.byTooltip('차감 포인트 설명'), findsNothing);
    expect(find.widgetWithText(TextField, '5'), findsOneWidget);
    await tester.tap(find.text('랜덤'));
    await tester.pumpAndSettle();
    await tester.enterText(find.widgetWithText(TextField, '3'), '4');
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(sent.last.$2, {
      'method': 'RANDOM',
      'winners': 4,
      'startsAt': '2030-01-01T10:00',
      'endsAt': '2030-01-02T18:30',
      'costPoints': 100,
      'minArticles': 2,
      'shown': 'abc',
    });
    expect(done()?['message'], '추첨을 수정했습니다.');
  });

  testWidgets('추첨은 고칠 수 있을 때만 수정 버튼이 있다', (tester) async {
    var edits = 0;
    Future<void> show(bool canEdit) => tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: GiveawayPanel(
                key: UniqueKey(),
                api: api,
                articlePath: '/a/7',
                giveaway: {'winners': 1, 'canCancel': true, 'canEdit': canEdit},
                onEdit: () => edits++))));
    await show(false);
    expect(find.text('추첨 수정'), findsNothing);
    expect(find.text('추첨 취소'), findsOneWidget);
    await show(true);
    await tester.tap(find.text('추첨 수정'));
    expect(edits, 1);
  });

  testWidgets('서버가 거부하면 이유를 보이고 입력은 남는다', (tester) async {
    answers['GET /a/7/poll/form'] = () => json({
          'locked': false,
          'form': {
            'title': '점심은?',
            'startsAt': '',
            'endsAt': '2030-01-02T18:30',
            'options': ['김밥', '국수'],
            'multiple': false,
            'resultVisibility': 'ALWAYS',
          }
        });
    answers['PUT /a/7/poll'] =
        () => json({'detail': '마감 일시는 지금보다 뒤여야 합니다.'}, 409);
    await open(tester, (context) => PollFormScreen.edit(context, api, '/a/7'));
    await tester.enterText(find.byType(TextField).at(0), '저녁은?');
    setTime(tester, '마감 일시', '2020-01-02T18:30');
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(find.text('마감 일시는 지금보다 뒤여야 합니다.'), findsOneWidget);
    expect(find.text('저녁은?'), findsOneWidget);

    // 쓰던 것이 있으면 나갈 때 묻습니다.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('입력한 내용을 버릴까요?'), findsOneWidget);
  });

  testWidgets('투표의 글쓴이는 마감하고 지운다', (tester) async {
    final poll = {
      'title': '점심은?',
      'stateLabel': '진행 중',
      'options': const [],
      'canEdit': true,
      'canClose': true,
      'canDelete': true,
    };
    answers['POST /a/7/poll/close'] = () => json({
          'message': '투표를 마감했습니다.',
          'state': {...poll, 'stateLabel': '마감', 'canClose': false}
        });
    answers['DELETE /a/7/poll'] = () => http.Response('', 204);
    var gone = 0, edits = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: PollPanel(
                api: api,
                articlePath: '/a/7',
                poll: poll,
                onEdit: () => edits++,
                onGone: () => gone++))));
    await tester.tap(find.text('투표 수정'));
    expect(edits, 1);
    await tester.tap(find.text('지금 마감'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '마감'));
    await tester.pumpAndSettle();
    expect(find.text('마감   0'), findsOneWidget);
    expect(find.text('지금 마감'), findsNothing);
    await tester.tap(find.text('투표 삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.last.$1, 'DELETE /a/7/poll');
    expect(gone, 1);
  });

  testWidgets('신청이 없는 추첨을 취소하면 글에서 사라진다', (tester) async {
    answers['POST /a/7/giveaway/cancel'] =
        () => json({'message': '추첨을 취소했습니다.', 'state': null});
    var gone = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: GiveawayPanel(
                api: api,
                articlePath: '/a/7',
                giveaway: const {'winners': 1, 'canCancel': true},
                onReload: () => gone++))));
    await tester.tap(find.text('추첨 취소'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty, reason: '먼저 묻는다');
    await tester.tap(find.widgetWithText(FilledButton, '추첨 취소'));
    await tester.pumpAndSettle();
    expect(gone, 1);
  });

  test('고른 때를 서버가 받는 글자로 만든다', () {
    expect(
        DateTimeField.format(DateTime(2030, 1, 2, 3, 4)), '2030-01-02T03:04');
  });
}
