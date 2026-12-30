import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/minigame/vote_screen.dart';
import 'package:javaboard_app/minigame/vote_form.dart';

import '../support/fake_server.dart';

/// 기능: A vs B를 고르고, 다음 vs를 올리고 추천합니다.
void main() {
  Map<String, dynamic> state(
          {bool done = false, bool up = false, bool mine = false}) =>
      {
        'today': {
          'id': 3,
          'term': '12월 30일 ~ 1월 5일',
          'a': '인텔',
          'b': 'AMD',
          'done': done,
          if (done) ...{
            'mine': 'B',
            'total': 128,
            'percentA': 38,
            'percentB': 62,
          },
        },
        'candidates': [
          {
            'id': 5,
            'rank': 1,
            'a': '맥',
            'b': '윈도우',
            'recommends': up ? 8 : 7,
            'recommended': up,
            'author': '파란하늘',
            'edits': 2,
          },
          if (mine)
            {
              'id': 6,
              'rank': 2,
              'a': '공랭',
              'b': '수랭',
              'recommends': 0,
              'author': '나',
              'mine': true,
              'editable': true,
            },
        ],
        'past': [
          {
            'day': '12-23',
            'a': '우분투',
            'b': '데비안',
            'winner': 'A',
            'percent': 62
          },
          {'day': '12-16'},
        ],
        'rules': ['추천이 가장 많은 vs가 다음에 걸립니다.'],
        'page': 1,
        'pages': 1,
      };
  const path = '/api/v1/games/vote';

  testWidgets('고르기 전에는 몫을 보이지 않고, 고르면 그 자리에 결과가 나온다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[];
    await show(
        tester,
        VoteScreen(
            session: await sessionWith({
          'GET $path': state(),
          'POST $path': {'message': 'AMD에 투표했습니다.', 'state': state(done: true)},
        }, sent: sent)));
    expect(find.text('128명'), findsNothing);
    expect(find.text('우분투 vs 데비안', findRichText: true), findsOneWidget);
    expect(find.text('비밀로 닫힌 vs'), findsOneWidget);
    await tester.tap(find.text('AMD'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('"vote":3,"choice":"B"'));
    expect(find.text('AMD에 투표했습니다.'), findsOneWidget);
    expect(find.text('128명'), findsOneWidget);
    expect(find.text('62%'), findsNWidgets(2), reason: '지금 것과 지난 것');
    expect(tester.takeException(), isNull);
  });

  testWidgets('추천은 본 것의 고친 횟수를 함께 보내고, 거절되면 까닭을 알리고 다시 받는다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[], asked = <String>[];
    final server = <String, Object?>{
      'GET $path': state(),
      'POST $path/candidates/5/recommend': {
        'message': null,
        'state': state(up: true)
      },
    };
    await show(
        tester,
        VoteScreen(
            session: await sessionWith(server, sent: sent, asked: asked)));
    await tester.tap(find.textContaining('추천 7'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('"on":true,"seen":2'));
    expect(find.textContaining('추천 8'), findsOneWidget);

    server['POST $path/candidates/5/recommend'] =
        json({'detail': '그사이 바뀐 vs입니다.'}, 409);
    asked.clear();
    await tester.tap(find.textContaining('추천 8'));
    await tester.pumpAndSettle();
    expect(find.text('그사이 바뀐 vs입니다.'), findsOneWidget);
    expect(asked.where((a) => a.contains(path)), hasLength(1),
        reason: '화면을 다시 받음');
    expect(find.textContaining('추천 7'), findsOneWidget);
  });

  testWidgets('내 vs를 올리고, 아직 올릴 수 없으면 칸 대신 까닭을 보인다', (tester) async {
    phone(tester, size: const Size(360, 1800));
    final sent = <String>[];
    final server = <String, Object?>{
      'GET $path': state(),
      'POST $path/candidates': {
        'message': '올렸습니다.',
        'state': {
          ...state(mine: true),
          'putUpWait': {
            'reason': 'vs는 7일에 하나만 올릴 수 있습니다.',
            'then': '1월 6일 18:00부터 올릴 수 있습니다.',
            'millis': 86400000 * 7,
          }
        }
      },
    };
    await show(
        tester, VoteScreen(session: await sessionWith(server, sent: sent)));
    await tester.tap(find.text('올리기'));
    await tester.pumpAndSettle();
    expect(find.text('두 칸을 모두 적어 주세요.'), findsOneWidget);
    expect(sent, isEmpty);
    await tester.enterText(find.byType(TextField).first, '공랭');
    await tester.enterText(find.byType(TextField).last, '수랭');
    await tester.tap(find.text('올리기'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('공랭'));
    expect(findTitle('공랭 vs 수랭'), findsOneWidget);
    expect(find.byType(VoteForm), findsNothing);
    expect(find.textContaining('7일에 하나만', findRichText: true), findsOneWidget);

    // 내 것만 고치고 지우며, 남의 것은 신고합니다.
    expect(find.text('수정'), findsOneWidget);
    expect(find.text('삭제'), findsOneWidget);
    expect(find.text('신고'), findsOneWidget);
    expect(tester.getTopLeft(find.text('신고')).dy,
        tester.getTopLeft(find.text('파란하늘')).dy,
        reason: '올린 회원과 한 줄');
    expect(tester.takeException(), isNull);
  });

  testWidgets('로그인하지 않으면 올리는 칸과 신고가 없고, 고르면 로그인을 연다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[];
    await show(
        tester,
        VoteScreen(
            session: await sessionWith({'GET $path': state()},
                sent: sent, login: false)));
    expect(find.byType(VoteForm), findsNothing);
    expect(find.text('신고'), findsNothing);
    await tester.tap(find.text('인텔'));
    await tester.pumpAndSettle();
    expect(find.byType(VoteScreen), findsNothing);
    expect(find.text('로그인'), findsWidgets);
    expect(sent, isEmpty);
  });
}
