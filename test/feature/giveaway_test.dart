import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/giveaway_panel.dart';

Map<String, dynamic> _giveaway({int applicants = 3, bool applied = false}) => {
      'methodLabel': '추첨',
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
              'message': '나눔을 신청했습니다.',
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

    await tester.tap(find.text('신청하기'));
    await tester.pumpAndSettle();
    expect(find.text('나눔을 신청할까요? 당첨되면 500점, 안 되면 50점이 빠집니다.'), findsOneWidget);
    expect(sent, isEmpty, reason: '확인하기 전에는 보내지 않음');

    await tester.tap(find.text('신청'));
    await tester.pumpAndSettle();
    expect(sent, ['/a/7/giveaway/apply']);
    expect(find.text('신청 취소'), findsOneWidget);
  });

  testWidgets('글을 다시 불러오면 새 신청 수를 보인다', (tester) async {
    await show(tester, _giveaway());
    expect(find.textContaining('신청 3명'), findsOneWidget);
    await show(tester, _giveaway(applicants: 9));
    expect(find.textContaining('신청 9명'), findsOneWidget);
  });
}
