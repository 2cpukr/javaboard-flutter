import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'giveaway_panel.dart';

/// 넣을 추첨이 글에서 보일 모습(웹의 미리보기와 같음). 누를 수는 없습니다. [form]은 서버에 보낼 값입니다.
class GiveawayPreview extends StatelessWidget {
  const GiveawayPreview(
      {super.key,
      required this.api,
      required this.form,
      required this.methodLabel,
      required this.feePercent});

  final ApiClient api;
  final Map<String, dynamic> form;
  final String methodLabel;

  /// 랜덤에서 당첨되지 않은 신청자가 내는 몫(%).
  final int feePercent;

  static const _conditions = [
    ('minJoinDays', '가입', '일'),
    ('minPoints', '포인트', '점'),
    ('minArticles', '게시글', '개'),
    ('minComments', '댓글', '개'),
  ];

  String? get _cost {
    final cost = form['costPoints'] as int;
    if (cost == 0) return null;
    if (form['method'] == 'FIRST_COME') return '신청할 때 $cost점';
    final fee = cost * feePercent ~/ 100;
    return '당첨되면 $cost점${fee > 0 ? ', 안 되면 $fee점' : ''}';
  }

  /// 서버가 글과 함께 주는 추첨과 같은 모양의 값.
  Map<String, dynamic> get _giveaway {
    final count = form['winners'] as int;
    final results = '${form['ladderResults'] ?? ''}'.split('\n');
    return {
      'methodLabel': methodLabel,
      'winners': count,
      'state': 'OPEN',
      'stateLabel': '신청 중',
      'applicants': 0,
      'endsAt': '${form['endsAt']}'.replaceAll('T', ' '),
      'canApply': true,
      if (_cost case final cost?) 'costText': cost,
      'checks': [
        for (final (name, label, unit) in _conditions)
          if (form[name] case final need?)
            {'label': label, 'need': '$need$unit 이상'},
      ],
      if (form['method'] == 'FIRST_COME') 'places': const [],
      if (form['method'] == 'LADDER')
        'ladder': {
          'results': [
            ...results,
            for (var i = results.length; i < count; i++) '꽝',
          ],
        },
    };
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('미리보기')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          IgnorePointer(
              child: GiveawayPanel(
                  api: api, articlePath: '', giveaway: _giveaway)),
        ]),
      );
}
