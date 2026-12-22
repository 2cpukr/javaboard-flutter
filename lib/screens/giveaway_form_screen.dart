import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../widgets/form_parts.dart';
import '../widgets/required_mark.dart';

/// 나눔·사다리 만들기(웹의 같은 화면과 같은 칸). 만든 뒤에는 고칠 수 없고 추첨 전에 취소만 할 수 있습니다.
/// 만들면 서버의 답(`message`, `state`)을 돌려주며 닫힙니다.
class GiveawayFormScreen extends StatefulWidget {
  const GiveawayFormScreen({
    super.key,
    required this.api,
    required this.articlePath,
    required this.limits,
  });

  final ApiClient api;
  final String articlePath;

  /// `GET .../giveaway/form`: maxWinners, pointsOn, feePercent, maxCost.
  final Map<String, dynamic> limits;

  /// 한도를 받아 화면을 엽니다.
  static Future<Map<String, dynamic>?> open(
      BuildContext context, ApiClient api, String articlePath) async {
    final limits =
        await api.get('$articlePath/giveaway/form') as Map<String, dynamic>;
    if (!context.mounted) return null;
    return Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => GiveawayFormScreen(
            api: api, articlePath: articlePath, limits: limits)));
  }

  @override
  State<GiveawayFormScreen> createState() => _GiveawayFormScreenState();
}

class _GiveawayFormScreenState extends State<GiveawayFormScreen> {
  static const _methods = [
    ('FIRST_COME', '선착순', '먼저 신청한 사람이 받습니다. 인원이 차면 바로 마감합니다.'),
    ('RANDOM', '추첨', '끝나는 일시에 서버가 신청한 사람 중에서 무작위로 뽑습니다. 다시 뽑을 수 없습니다.'),
    (
      'LADDER',
      '사다리 타기',
      '결과 수만큼 참가를 받고, 자리가 다 차거나 끝나는 일시가 되면 서버가 사다리를 그려 결과를 정합니다. '
          '참가한 사람의 닉네임과 결과가 글에 보입니다. 포인트는 쓰지 않습니다.'
    ),
  ];

  String _method = 'FIRST_COME';
  bool _touched = false;
  final _startsAt = TextEditingController();
  final _endsAt = TextEditingController();
  final _winners = TextEditingController(text: '1');
  final _cost = TextEditingController(text: '0');
  final _results = [
    TextEditingController(),
    TextEditingController(),
    TextEditingController(),
  ];
  final _conditions = {
    'minJoinDays': TextEditingController(),
    'minPoints': TextEditingController(),
    'minArticles': TextEditingController(),
    'minComments': TextEditingController(),
  };
  final _once = RequestKey();

  bool get _ladder => _method == 'LADDER';
  bool get _pointsOn => widget.limits['pointsOn'] == true;

  void _touch() => _touched = true;

  @override
  void initState() {
    super.initState();
    for (final field in [_winners, _cost, ..._results, ..._conditions.values]) {
      field.addListener(_touch);
    }
  }

  @override
  void dispose() {
    for (final field in [
      _startsAt,
      _endsAt,
      _winners,
      _cost,
      ..._results,
      ..._conditions.values,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<Object?> _send() {
    final results = [
      for (final result in _results)
        if (result.text.trim().isNotEmpty) result.text.trim(),
    ];
    if (_ladder && results.length < 2) {
      throw FormProblem('사다리 결과를 2개 이상 입력해 주세요.');
    }
    if (_endsAt.text.isEmpty) throw FormProblem('끝나는 일시를 골라 주세요.');
    final conditions = {
      for (final entry in _conditions.entries)
        if (int.tryParse(entry.value.text) case final n?) entry.key: n,
    };
    if (conditions.isEmpty) throw FormProblem('신청 조건을 하나 이상 넣어 주세요.');
    return widget.api.postOnce(_once, '${widget.articlePath}/giveaway', {
      'method': _method,
      'winners': _ladder ? results.length : int.tryParse(_winners.text),
      if (_ladder) 'ladderResults': results.join('\n'),
      'startsAt': _startsAt.text,
      'endsAt': _endsAt.text,
      'costPoints': _pointsOn && !_ladder ? (int.tryParse(_cost.text) ?? 0) : 0,
      ...conditions,
    });
  }

  Widget _number(TextEditingController controller, String label,
          {bool required = false, String? help}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
              label: required ? RequiredLabel(label) : Text(label),
              helperText: help,
              helperMaxLines: 4),
        ),
      );

  @override
  Widget build(BuildContext context) => FormPage(
        title: '나눔·사다리 만들기',
        action: '만들기',
        changed: () => _touched,
        send: () async => _send(),
        children: [
          const FormHelp('만든 뒤에는 고칠 수 없고, 당첨자가 정해지기 전까지 취소만 할 수 있습니다.'),
          const FormHeading('나눔 방법', required: true),
          ChoiceRows<String>(
            choices: _methods,
            value: _method,
            onChanged: (v) => setState(() {
              _touched = true;
              _method = v;
            }),
          ),
          if (_ladder) ...[
            const FormHeading('사다리 결과',
                required: true, help: '2~10개. 결과 수가 참가 인원입니다.'),
            for (var i = 0; i < _results.length; i++)
              TextField(
                key: ObjectKey(_results[i]),
                controller: _results[i],
                maxLength: 20,
                decoration: InputDecoration(
                  labelText: '결과 ${i + 1}',
                  hintText: i == 0 ? '커피' : '꽝',
                  counterText: '',
                  suffixIcon: _results.length > 2
                      ? IconButton(
                          tooltip: '결과 ${i + 1} 빼기',
                          icon: const Icon(Icons.close),
                          onPressed: () =>
                              setState(() => _results.removeAt(i).dispose()))
                      : null,
                ),
              ),
            if (_results.length < 10)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                    onPressed: () => setState(() => _results
                        .add(TextEditingController()..addListener(_touch))),
                    icon: const Icon(Icons.add),
                    label: const Text('결과 더하기')),
              ),
          ] else
            _number(_winners, '나눔 인원',
                required: true,
                help: '1~${widget.limits['maxWinners'] ?? 100}명'),
          const SizedBox(height: 12),
          DateTimeField(
              controller: _startsAt,
              label: '시작 일시',
              help: '비우면 지금부터 신청을 받습니다.',
              onChanged: _touch),
          const SizedBox(height: 12),
          DateTimeField(
              controller: _endsAt,
              label: '끝나는 일시',
              required: true,
              help: '나눔 기간은 최대 1년입니다.',
              onChanged: _touch),
          if (_pointsOn && !_ladder)
            _number(_cost, '차감 포인트',
                help: '당첨된 사람에게서 빠지는 포인트(사라짐). 당첨되지 않은 신청자는 이것의 '
                    '${widget.limits['feePercent']}%를 내고, 그 포인트는 글쓴이에게 갑니다. '
                    '포인트가 모자라면 신청할 수 없습니다. 최대 ${widget.limits['maxCost']}점.'),
          const FormHeading('신청 조건',
              required: true, help: '하나 이상 넣으세요. 빈 칸은 조건이 아닙니다.'),
          _number(_conditions['minJoinDays']!, '가입한 지 며칠 이상'),
          if (_pointsOn) _number(_conditions['minPoints']!, '포인트 얼마 이상'),
          _number(_conditions['minArticles']!, '게시글 몇 개 이상'),
          _number(_conditions['minComments']!, '댓글 몇 개 이상'),
          const SizedBox(height: 16),
          const FormHelp('신청한 사람이 누구인지는 글쓴이를 포함해 아무에게도 보이지 않고, 신청한 사람 수만 보입니다. '
              '당첨자는 글에 닉네임이 보이고 알림을 받습니다. 주소 같은 정보는 쪽지로 주고받으세요. '
              '내가 차단한 회원은 신청할 수 없습니다.'),
          const RequiredNote(),
        ],
      );
}
