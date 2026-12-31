import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/vote_buttons.dart';
import 'package:javaboard_app/board/word_box.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

Map<String, dynamic> _votes(
        {int up = 0, int down = 0, String? mine, bool canVote = true}) =>
    {
      'recommend': true,
      'disrecommend': true,
      'recommends': up,
      'disrecommends': down,
      'mine': mine,
      'canVote': canVote,
    };

/// 버튼이 마지막으로 알린 상태.
ArticleVotes? _now;

WordBox _box(WidgetTester tester, String name) =>
    tester.widget<WordBox>(wordBox(name));

Future<void> _show(
        WidgetTester tester, ApiClient api, Map<String, dynamic> votes) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoteButtons(
            api: api,
            articlePath: '/api/v1/boards/free/articles/7',
            votes: ArticleVotes.from(votes),
            onChanged: (now) => _now = now),
      ),
    ));

void main() {
  testWidgets('누르면 답이 올 때까지 잠기고, 답의 수와 문구를 보임', (tester) async {
    var sent = 0;
    final answer = Completer<http.Response>();
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) {
          sent++;
          expect(req.url.path, '/api/v1/boards/free/articles/7/vote');
          expect(req.method, 'PUT');
          expect(jsonDecode(req.body), {'type': 'UP'});
          return answer.future;
        }));
    await _show(tester, api, _votes(up: 3));
    expect(wordBox('추천'), findsOneWidget);

    await tester.tap(wordBox('추천'));
    await tester.pump();
    await tester.tap(wordBox('추천'));
    await tester.tap(wordBox('비추천'));
    await tester.pump();
    expect(sent, 1, reason: '답을 받기 전의 연타는 보내지 않음');

    answer.complete(
        json({'message': '추천했습니다.', 'state': _votes(up: 4, mine: 'UP')}));
    await tester.pumpAndSettle();
    expect(_now?.recommends, 4);
    expect(find.text('추천했습니다.'), findsOneWidget);
    expect(_box(tester, '추천').pressed, isTrue);
    expect(_box(tester, '비추천').pressed, isFalse);
  });

  testWidgets('누른 것을 다시 누르면 취소를 보냄(다시 보내도 되는 DELETE)', (tester) async {
    final sent = <String>[];
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent.add(req.method);
          return json({'message': '추천을 취소했습니다.', 'state': _votes(up: 3)});
        }));
    await _show(tester, api, _votes(up: 4, mine: 'UP'));
    await tester.tap(wordBox('추천'));
    await tester.pumpAndSettle();
    expect(sent, ['DELETE']);
    expect(_now?.recommends, 3);
    expect(_box(tester, '추천').pressed, isFalse);
  });

  testWidgets('다른 요청이 먼저 처리된 409는 문구를 보이고 글을 다시 읽어 맞춤', (tester) async {
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async => req.method == 'PUT'
            ? json({'detail': '이미 처리된 비추천입니다. 화면을 새로 고쳐 확인하세요.'}, 409)
            : json({'article': {}, 'votes': _votes(down: 1, mine: 'DOWN')})));
    await _show(tester, api, _votes(up: 1, mine: 'UP'));
    await tester.tap(wordBox('비추천'));
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 처리된 비추천'), findsOneWidget);
    expect((_now?.recommends, _now?.disrecommends), (0, 1));
    expect(_box(tester, '비추천').pressed, isTrue);
  });

  testWidgets('로그인하지 않았으면 누를 수 없음', (tester) async {
    var sent = 0;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent++;
          return json({});
        }));
    await _show(tester, api, _votes(up: 2, canVote: false));
    await tester.tap(wordBox('추천'));
    await tester.pump();
    expect(sent, 0);
  });

  Future<void> open(WidgetTester tester, {required bool mine}) async {
    phone(tester, size: const Size(360, 1200));
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'board': {'secretMode': 'NONE', 'listScope': 'ALL'},
        'permissions': {'comment': true},
      },
      'GET /api/v1/boards/free/articles/7': {
        'article': {
          'id': 7,
          'title': '제목',
          'content': '본문입니다',
          'author': '가람',
          'writtenAt': '2026-12-27',
          'views': 12,
          'mine': mine,
        },
        'votes': _votes(up: 3, canVote: !mine),
        'permissions': {'comment': true},
        'comments': {'items': [], 'count': 0},
      },
      'PUT /api/v1/boards/free/articles/7/vote': {
        'message': '추천했습니다.',
        'state': _votes(up: 4, mine: 'UP'),
      },
    });
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
  }

  testWidgets('글 화면: 수는 제목 아래 조회 옆에, 누르면 그 수가 바뀜', (tester) async {
    await open(tester, mine: false);
    final count = find.textContaining('조회 12   추천 3   비추천 0');
    expect(count, findsOneWidget);
    expect(tester.getRect(count).bottom,
        lessThan(tester.getRect(find.text('본문입니다')).top));
    await tester.tap(wordBox('추천'));
    await tester.pumpAndSettle();
    expect(find.textContaining('조회 12   추천 4   비추천 0'), findsOneWidget);
  });

  testWidgets('내 글이면 버튼 없이 제목 아래의 수만 보임', (tester) async {
    await open(tester, mine: true);
    expect(find.textContaining('추천 3   비추천 0'), findsOneWidget);
    expect(wordBox('추천'), findsNothing);
    expect(wordBox('비추천'), findsNothing);
  });
}
