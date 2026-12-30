import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/board/vote_buttons.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart' show json;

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

Future<void> _show(
        WidgetTester tester, ApiClient api, Map<String, dynamic> votes) =>
    tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: VoteButtons(
            api: api,
            articlePath: '/api/v1/boards/free/articles/7',
            votes: ArticleVotes.from(votes)),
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
    expect(find.byTooltip('추천'), findsOneWidget);

    await tester.tap(find.byTooltip('추천'));
    await tester.pump();
    await tester.tap(find.byTooltip('추천'));
    await tester.tap(find.byTooltip('비추천'));
    await tester.pump();
    expect(sent, 1, reason: '답을 받기 전의 연타는 보내지 않음');

    answer.complete(
        json({'message': '추천했습니다.', 'state': _votes(up: 4, mine: 'UP')}));
    await tester.pumpAndSettle();
    expect(find.text('4'), findsOneWidget);
    expect(find.text('추천했습니다.'), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up), findsOneWidget);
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
    await tester.tap(find.byTooltip('추천'));
    await tester.pumpAndSettle();
    expect(sent, ['DELETE']);
    expect(find.text('3'), findsOneWidget);
    expect(find.byIcon(Icons.thumb_up_outlined), findsOneWidget);
  });

  testWidgets('다른 요청이 먼저 처리된 409는 문구를 보이고 글을 다시 읽어 맞춤', (tester) async {
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async => req.method == 'PUT'
            ? json({'detail': '이미 처리된 비추천입니다. 화면을 새로 고쳐 확인하세요.'}, 409)
            : json({'article': {}, 'votes': _votes(down: 1, mine: 'DOWN')})));
    await _show(tester, api, _votes(up: 1, mine: 'UP'));
    await tester.tap(find.byTooltip('비추천'));
    await tester.pumpAndSettle();
    expect(find.textContaining('이미 처리된 비추천'), findsOneWidget);
    expect(find.bySemanticsLabel('추천 0'), findsOneWidget);
    expect(find.bySemanticsLabel('비추천 1'), findsOneWidget);
  });

  testWidgets('로그인하지 않았거나 내 글이면 수만 보이고 누를 수 없음', (tester) async {
    var sent = 0;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent++;
          return json({});
        }));
    await _show(tester, api, _votes(up: 2, canVote: false));
    await tester.tap(find.byTooltip('추천'));
    await tester.pump();
    expect(sent, 0);
  });

  testWidgets('내 글이면 버튼 없이 수를 글자로만 보임', (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: VoteButtons(
                api: ApiClient(baseUrl: 'http://server'),
                articlePath: '/api/v1/boards/free/articles/7',
                votes: ArticleVotes.from(_votes(up: 3, canVote: false)),
                mine: true))));
    expect(find.text('추천 3   비추천 0'), findsOneWidget);
    expect(find.byTooltip('추천'), findsNothing);
  });
}
