import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../widgets/form_parts.dart';
import '../widgets/note_button.dart';
import '../widgets/required_mark.dart';

/// 사다리에서 남는 자리의 결과를 채운 말("커피, 치킨, 꽝 3개"). 채우는 것은 서버가 합니다(웹 `ladder-form.js`와 같음).
String ladderWords(String results, int entrants) {
  final written = _lines(results);
  final left = entrants - written.length;
  return [...written, if (left > 0) '꽝 $left개'].join(', ');
}

List<String> _lines(String results) => [
      for (final line in results.split('\n'))
        if (line.trim().isNotEmpty) line.trim(),
    ];

/// 나눔이나 사다리 넣기·수정(웹의 같은 창과 같은 칸). 방식을 탭으로 고르고 그 방식의 칸만 보입니다(사용자 결정
/// 2026-12-29). 새것은 글을 쓸 때만 넣습니다: 여기서는 값만 돌려주고, 글과
/// 함께 보냅니다. 올린 것은 신청한 회원이 없고 사이트가 정한 시간 안일 때만 고칩니다: 저장하고 서버의 답(`message`,
/// `state`)을 돌려줍니다.
class GiveawayFormScreen extends StatefulWidget {
  const GiveawayFormScreen(
      {super.key,
      required this.api,
      required this.limits,
      this.ladder = false,
      this.articlePath,
      this.form});

  final ApiClient api;

  /// `GET .../giveaway/limits`: maxWinners, minLanes, maxLanes, pointsOn, feePercent, maxCost.
  final Map<String, dynamic> limits;

  /// 채워 열 값이 없을 때 사다리 탭으로 엽니다.
  final bool ladder;

  /// 고칠 때만: 나눔이나 사다리가 있는 글.
  final String? articlePath;

  /// 채워 열 값: 고칠 값이나 쓰고 있는 글에 이미 넣은 것.
  final Map<String, dynamic>? form;

  static bool isLadder(Map<String, dynamic> form) => form['method'] == 'LADDER';

  static Future<Map<String, dynamic>> _limits(
          ApiClient api, String boardPath) async =>
      await api.get('$boardPath/giveaway/limits') as Map<String, dynamic>;

  static Future<Map<String, dynamic>?> _open(
          BuildContext context, GiveawayFormScreen screen) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

  /// 올린 것을 고칠 값을 받아 화면을 엽니다. [boardPath]는 `/api/v1/boards/{코드}`.
  static Future<Map<String, dynamic>?> edit(BuildContext context, ApiClient api,
      String boardPath, String articlePath) async {
    final form =
        await api.get('$articlePath/giveaway/form') as Map<String, dynamic>;
    final limits = await _limits(api, boardPath);
    if (!context.mounted) return null;
    return _open(
        context,
        GiveawayFormScreen(
            api: api,
            limits: limits,
            articlePath: articlePath,
            form: form));
  }

  /// 쓰고 있는 글에 넣을 값을 받습니다. 넣지 않고 나가면 null.
  static Future<Map<String, dynamic>?> fill(
      BuildContext context, ApiClient api, String boardPath,
      {required bool ladder, Map<String, dynamic>? draft}) async {
    final limits = await _limits(api, boardPath);
    if (!context.mounted) return null;
    return _open(
        context,
        GiveawayFormScreen(
            api: api, limits: limits, ladder: ladder, form: draft));
  }

  @override
  State<GiveawayFormScreen> createState() => _GiveawayFormScreenState();
}

class _GiveawayFormScreenState extends State<GiveawayFormScreen>
    with SingleTickerProviderStateMixin {
  static const _methods = [
    ('FIRST_COME', '선착순', '먼저 신청한 사람이 받습니다. 인원이 차면 바로 마감합니다.'),
    ('RANDOM', '추첨', '끝나는 때에 신청한 사람 중에서 무작위로 뽑습니다.'),
    ('LADDER', '사다리', '참가한 사람들이 사다리를 타서 결과를 나눠 갖습니다.'),
  ];

  late final Map<String, dynamic> _form = widget.form ?? const {};
  late final _tabs = TabController(
      length: _methods.length,
      vsync: this,
      initialIndex: _methods.indexWhere((m) =>
          m.$1 ==
          (_form['method'] ?? (widget.ladder ? 'LADDER' : 'FIRST_COME'))));
  bool _touched = false;
  late final _startsAt = _field('startsAt');
  late final _endsAt = _field('endsAt');

  /// 인원은 나눔과 사다리가 따로 갖습니다(한도와 처음 값이 다름).
  late final _winners = _people(false, '1');
  late final _lanes = _people(true, '5');
  late final _cost = _field('costPoints', '0');
  late final _results = _field('ladderResults');
  late final _conditions = {
    for (final name in [
      'minJoinDays',
      'minPoints',
      'minArticles',
      'minComments'
    ])
      name: _field(name),
  };

  TextEditingController _field(String name, [String start = '']) =>
      TextEditingController(text: '${_form[name] ?? start}');

  TextEditingController _people(bool ladder, String start) =>
      TextEditingController(
          text: _form.isNotEmpty &&
                  GiveawayFormScreen.isLadder(_form) == ladder
              ? '${_form['winners'] ?? start}'
              : start);

  String get _method => _methods[_tabs.index].$1;
  bool get _ladder => _method == 'LADDER';
  bool get _editing => widget.articlePath != null;
  bool get _pointsOn => widget.limits['pointsOn'] == true;
  int get _entrants => int.tryParse((_ladder ? _lanes : _winners).text) ?? 0;

  void _touch() => _touched = true;

  @override
  void initState() {
    super.initState();
    for (final field in [
      _winners,
      _lanes,
      _cost,
      _results,
      ..._conditions.values
    ]) {
      field.addListener(_touch);
    }
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) {
        setState(_touch);
      }
    });
  }

  @override
  void dispose() {
    _tabs.dispose();
    for (final field in [
      _startsAt,
      _endsAt,
      _winners,
      _lanes,
      _cost,
      _results,
      ..._conditions.values,
    ]) {
      field.dispose();
    }
    super.dispose();
  }

  /// 결과가 인원보다 많으면 그 말, 아니면 null.
  String? get _tooMany {
    final count = _lines(_results.text).length;
    return _entrants > 0 && count > _entrants
        ? '결과가 $count개로 인원 $_entrants명보다 많습니다.'
        : null;
  }

  Future<Object?> _send() async {
    final (min, max) = _ladder
        ? (widget.limits['minLanes'] ?? 2, widget.limits['maxLanes'] ?? 10)
        : (1, widget.limits['maxWinners'] ?? 100);
    if (_entrants < min || _entrants > max) {
      throw FormProblem('인원은 $min~$max명입니다.');
    }
    if (_ladder && _lines(_results.text).isEmpty) {
      throw FormProblem('결과를 하나 이상 입력해 주세요.');
    }
    if (_ladder && _tooMany != null) throw FormProblem(_tooMany!);
    if (_endsAt.text.isEmpty) throw FormProblem('끝나는 일시를 골라 주세요.');
    final conditions = {
      for (final entry in _conditions.entries)
        if (int.tryParse(entry.value.text) case final n?) entry.key: n,
    };
    if (conditions.isEmpty) throw FormProblem('신청 조건을 하나 이상 넣어 주세요.');
    final body = {
      'method': _method,
      'winners': _entrants,
      if (_ladder) 'ladderResults': _lines(_results.text).join('\n'),
      'startsAt': _startsAt.text,
      'endsAt': _endsAt.text,
      'costPoints': _pointsOn && !_ladder ? (int.tryParse(_cost.text) ?? 0) : 0,
      ...conditions,
      // 고칠 값을 받은 뒤 다른 곳에서 바뀌었으면 서버가 저장하지 않고 알립니다.
      if (_form['shown'] case final shown?) 'shown': shown,
    };
    return _editing
        ? widget.api.put('${widget.articlePath}/giveaway', body)
        : body;
  }

  Widget _number(TextEditingController controller, String label,
          {bool required = false, String? help, Widget? trailing}) =>
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
              label: required ? RequiredLabel(label) : Text(label),
              helperText: help,
              helperMaxLines: 4,
              suffixIcon: trailing),
        ),
      );

  /// 고른 방식의 인원 칸. 그 방식이 무엇인지는 물음표 뒤에 둡니다.
  Widget _count(TextEditingController controller, Object min, Object max) {
    final (_, name, note) = _methods[_tabs.index];
    return _number(controller, '인원',
        required: true,
        help: '$min~$max명',
        trailing: NoteButton(about: name, note: note));
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: '나눔·사다리 ${_editing ? '수정' : '넣기'}',
        action: _editing ? '수정' : '넣기',
        changed: () => _touched,
        send: _send,
        children: [
          TabBar(controller: _tabs, tabs: [
            for (final (_, name, _) in _methods) Tab(text: name),
          ]),
          const SizedBox(height: 8),
          if (_ladder) ...[
            _count(_lanes, widget.limits['minLanes'] ?? 2,
                widget.limits['maxLanes'] ?? 10),
            const SizedBox(height: 12),
            TextField(
              controller: _results,
              minLines: 3,
              maxLines: 10,
              keyboardType: TextInputType.multiline,
              decoration: const InputDecoration(
                  label: RequiredLabel('결과'),
                  alignLabelWithHint: true,
                  hintText: '커피\n치킨',
                  helperText: '한 줄에 하나씩, 남는 자리는 꽝'),
            ),
            ListenableBuilder(
              listenable: Listenable.merge([_lanes, _results]),
              builder: (context, _) => _lines(_results.text).isEmpty ||
                      _entrants == 0
                  ? const SizedBox.shrink()
                  : Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                          _tooMany ??
                              '$_entrants명이 나눠 갖는 결과: '
                                  '${ladderWords(_results.text, _entrants)}',
                          style: _tooMany == null
                              ? null
                              : TextStyle(
                                  color: Theme.of(context).colorScheme.error)),
                    ),
            ),
          ] else
            _count(_winners, 1, widget.limits['maxWinners'] ?? 100),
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
              help: '기간은 최대 1년입니다.',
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
          FormHelp(
              '${_ladder ? '자리가 다 차거나 끝나는 때가 되면 서버가 사다리를 그려 결과를 정하고, 참가한 사람의 닉네임과 결과가 글에 보입니다. ' : '누가 신청했는지는 아무에게도 보이지 않고, 당첨자만 글에 닉네임이 보이고 알림을 받습니다. 주소 같은 정보는 쪽지로 주고받으세요. '}'
              '내가 차단한 회원은 신청할 수 없습니다. 글을 올린 뒤 고칠 수 있는 시간이 지나거나 신청한 회원이 생기면 '
              '고칠 수 없고 취소만 할 수 있습니다.'),
          const RequiredNote(),
        ],
      );
}
