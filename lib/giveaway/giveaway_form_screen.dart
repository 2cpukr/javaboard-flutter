import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../api/api_client.dart';
import '../widgets/form_parts.dart';
import '../widgets/note_button.dart';
import '../widgets/required_mark.dart';
import '../widgets/toast.dart';
import 'giveaway_preview.dart';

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

/// 추첨 넣기·수정(웹의 같은 창과 같은 칸). 방식을 탭으로 고르고 그 방식의 칸만 보입니다(사용자 결정
/// 2026-12-29). 이름은 칸 앞에 두고 긴 설명은 물음표 안에 넣어 한눈에 보입니다(사용자 결정 2026-12-30). 새것은 글을 쓸 때만 넣습니다: 여기서는 값만 돌려주고, 글과
/// 함께 보냅니다. 올린 것은 신청한 회원이 없고 사이트가 정한 시간 안일 때만 고칩니다: 저장하고 서버의 답(`message`,
/// `state`)을 돌려줍니다.
class GiveawayFormScreen extends StatefulWidget {
  const GiveawayFormScreen(
      {super.key,
      required this.api,
      required this.limits,
      this.articlePath,
      this.form});

  final ApiClient api;

  /// `GET .../giveaway/limits`: maxWinners, minLanes, maxLanes, pointsOn, feePercent, maxCost.
  final Map<String, dynamic> limits;

  /// 고칠 때만: 추첨이 있는 글.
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
            api: api, limits: limits, articlePath: articlePath, form: form));
  }

  /// 쓰고 있는 글에 넣을 값을 받습니다. 넣지 않고 나가면 null.
  static Future<Map<String, dynamic>?> fill(
      BuildContext context, ApiClient api, String boardPath,
      {Map<String, dynamic>? draft}) async {
    final limits = await _limits(api, boardPath);
    if (!context.mounted) return null;
    return _open(
        context, GiveawayFormScreen(api: api, limits: limits, form: draft));
  }

  @override
  State<GiveawayFormScreen> createState() => _GiveawayFormScreenState();
}

class _GiveawayFormScreenState extends State<GiveawayFormScreen>
    with SingleTickerProviderStateMixin {
  static const _methods = [
    ('FIRST_COME', '선착순', '먼저 신청한 사람이 받습니다. 인원이 차면 바로 마감합니다.'),
    ('RANDOM', '랜덤', '끝나는 때에 신청한 사람 중에서 랜덤으로 뽑습니다.'),
    (
      'LADDER',
      '사다리',
      '신청한 사람들이 사다리를 타서 결과를 나눠 갖습니다. 자리가 다 차거나 끝나는 때가 되면 서버가 사다리를 그립니다.'
    ),
  ];

  late final Map<String, dynamic> _form = widget.form ?? const {};
  late final _tabs = TabController(
      length: _methods.length,
      vsync: this,
      initialIndex: _methods
          .indexWhere((m) => m.$1 == (_form['method'] ?? 'FIRST_COME')));
  bool _touched = false;

  /// 선착순·랜덤의 값을 아직 받은 적이 없는 새 추첨.
  late final bool _fresh =
      !_editing && (_form.isEmpty || GiveawayFormScreen.isLadder(_form));

  /// 새 추첨의 선착순은 2명·10점, 랜덤은 1명·0점으로 시작합니다(사용자 결정 2026-12-30, 웹과 같음).
  /// 직접 고친 칸은 여기서 빠져 탭을 바꿔도 남습니다.
  late final _starting = {
    if (_fresh) ...{
      _winners: (first: '2', random: '1'),
      _cost: (first: _firstComeCost, random: '0'),
    }
  };

  String get _firstComeCost {
    final max = widget.limits['maxCost'];
    return '${max is int && max < 10 ? max : 10}';
  }

  /// 고치지 않은 칸을 고른 탭의 처음 값으로.
  void _startTab() {
    if (_ladder) return;
    final starts = {..._starting};
    for (final MapEntry(key: field, value: start) in starts.entries) {
      field.text = _method == 'RANDOM' ? start.random : start.first;
    }
    _starting.addAll(starts);
  }

  late final _startsAt = _field('startsAt');

  /// 새 추첨은 다음 정각부터 1주일 뒤에 끝납니다(웹과 같음).
  late final _endsAt = _field('endsAt', _form.isEmpty ? _inAWeek() : '');

  static String _inAWeek() {
    final now = DateTime.now();
    return DateTimeField.format(
        DateTime(now.year, now.month, now.day + 7, now.hour + 1));
  }

  /// 인원은 사다리와 나머지가 따로 갖습니다(한도와 처음 값이 다름).
  late final _winners = _people(false, _fresh ? '2' : '1');
  late final _lanes = _people(true, '5');
  late final _cost = _fresh
      ? TextEditingController(text: _firstComeCost)
      : _field('costPoints', '0');
  late final _results = _field('ladderResults');

  /// 신청 조건. 새 추첨은 이 값으로 채워 열고(사용자 결정 2026-12-30, 웹과 같음), 있던 것은 그 값 그대로입니다.
  late final _conditions = {
    for (final (name, start) in [
      ('minJoinDays', '7'),
      ('minPoints', '1'),
      ('minArticles', '1'),
      ('minComments', '1'),
    ])
      name: _field(name, _form.isEmpty ? start : ''),
  };

  TextEditingController _field(String name, [String start = '']) =>
      TextEditingController(text: '${_form[name] ?? start}');

  TextEditingController _people(
          bool ladder, String start) =>
      TextEditingController(
          text: _form.isNotEmpty && GiveawayFormScreen.isLadder(_form) == ladder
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
    for (final field in [..._starting.keys]) {
      var text = field.text;
      // 커서만 옮긴 것은 고친 것이 아닙니다.
      field.addListener(() {
        if (field.text != text) _starting.remove(field);
        text = field.text;
      });
    }
    _tabs.addListener(() {
      if (_tabs.indexIsChanging) {
        setState(() {
          _touch();
          _startTab();
        });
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

  /// 칸을 살펴 서버에 보낼 값으로. 모자란 것이 있으면 [FormProblem]을 던집니다.
  Map<String, dynamic> _filled() {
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
    return {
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
  }

  Future<Object?> _send() async {
    final body = _filled();
    return _editing
        ? widget.api.put('${widget.articlePath}/giveaway', body)
        : body;
  }

  /// 글에 넣었을 때의 추첨 상자를 봅니다(웹의 미리보기와 같음).
  void _preview() {
    final Map<String, dynamic> filled;
    try {
      filled = _filled();
    } on FormProblem catch (e) {
      return toast(context, '$e');
    }
    FocusScope.of(context).unfocus();
    Navigator.of(context).push(MaterialPageRoute<void>(
        builder: (_) => GiveawayPreview(
            api: widget.api,
            form: filled,
            methodLabel: _methods[_tabs.index].$2,
            feePercent: (widget.limits['feePercent'] as num?)?.toInt() ?? 0)));
  }

  /// 숫자 칸. [about]은 낭독기가 읽을 이름.
  Widget _number(TextEditingController controller, String about) =>
      MergeSemantics(
        child: Semantics(
          label: about,
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            decoration: const InputDecoration(
                isDense: true,
                border: OutlineInputBorder(),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 8, vertical: 10)),
          ),
        ),
      );

  /// 숫자 칸과 단위, 그 뒤의 것.
  Widget _amount(TextEditingController controller, String about, String unit,
          List<Widget> after) =>
      // 큰 글자에서 자리가 모자라면 다음 줄로.
      Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            SizedBox(
                width: _room(context, 80), child: _number(controller, about)),
            Text(unit),
            ...after,
          ]);

  /// 고른 방식의 인원 칸. 그 방식이 무엇인지는 물음표 뒤에 둡니다.
  Widget _count(TextEditingController controller, String range) {
    final (_, name, note) = _methods[_tabs.index];
    return _Line('인원',
        required: true,
        child: _amount(controller, '인원 (필수)', '명', [
          FormHelp(range),
          NoteButton(about: name, note: note),
        ]));
  }

  /// 신청 조건 하나: 짧은 이름, 칸, 단위.
  Widget _condition(String field, String name, String unit, String about) =>
      Expanded(
        child: Row(children: [
          SizedBox(
              width: _room(context, 46),
              child: ExcludeSemantics(child: Text(name))),
          Expanded(child: _number(_conditions[field]!, about)),
          const SizedBox(width: 4),
          Text(unit),
        ]),
      );

  @override
  Widget build(BuildContext context) {
    final conditions = [
      _condition('minJoinDays', '가입', '일 이상', '가입한 지 며칠 이상'),
      if (_pointsOn) _condition('minPoints', '포인트', '점 이상', '포인트 얼마 이상'),
      _condition('minArticles', '게시글', '개 이상', '게시글 몇 개 이상'),
      _condition('minComments', '댓글', '개 이상', '댓글 몇 개 이상'),
    ];
    // 큰 글자에서는 한 줄에 하나씩.
    final perLine = MediaQuery.textScalerOf(context).scale(14) > 18 ? 1 : 2;
    return FormPage(
      title: '추첨 ${_editing ? '수정' : '넣기'}',
      action: _editing ? '수정' : '넣기',
      changed: () => _touched,
      send: _send,
      children: [
        TabBar(controller: _tabs, tabs: [
          for (final (_, name, _) in _methods) Tab(text: name),
        ]),
        const SizedBox(height: 8),
        if (_ladder) ...[
          _count(_lanes,
              '${widget.limits['minLanes'] ?? 2}~${widget.limits['maxLanes'] ?? 10}명'),
          _Line(
            '결과',
            required: true,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              MergeSemantics(
                child: Semantics(
                  label: '결과 (필수)',
                  child: TextField(
                    controller: _results,
                    minLines: 3,
                    maxLines: 10,
                    keyboardType: TextInputType.multiline,
                    decoration: const InputDecoration(
                        isDense: true,
                        border: OutlineInputBorder(),
                        hintText: '커피\n치킨'),
                  ),
                ),
              ),
              const SizedBox(height: 4),
              const FormHelp('한 줄에 하나씩, 남는 자리는 꽝'),
              ListenableBuilder(
                listenable: Listenable.merge([_lanes, _results]),
                builder: (context, _) => _tooMany == null
                    ? const SizedBox.shrink()
                    : Text(_tooMany!,
                        style: TextStyle(
                            color: Theme.of(context).colorScheme.error)),
              ),
            ]),
          ),
        ] else
          _count(_winners, '최대 ${widget.limits['maxWinners'] ?? 100}명'),
        _Line('시작',
            child: DateTimeField(
                controller: _startsAt,
                label: '시작 일시',
                empty: '지금 바로',
                onChanged: _touch)),
        _Line('끝',
            required: true,
            child: DateTimeField(
                controller: _endsAt,
                label: '끝나는 일시',
                required: true,
                empty: '날짜와 시각',
                onChanged: _touch)),
        if (_pointsOn && !_ladder)
          _Line('차감 포인트',
              child: _amount(_cost, '차감 포인트', '점', [
                NoteButton(
                    about: '차감 포인트',
                    note: _method == 'RANDOM'
                        ? '당첨된 사람에게서 빠지는 포인트입니다(사라짐, 최대 '
                            '${widget.limits['maxCost']}점). 당첨되지 않은 신청자는 이것의 '
                            '${widget.limits['feePercent']}%를 내고, 그 포인트는 글쓴이에게 갑니다. '
                            '포인트가 모자라면 신청할 수 없습니다.'
                        : '신청하는 순간 빠지는 포인트입니다(사라짐, 최대 '
                            '${widget.limits['maxCost']}점). 신청을 취소하거나 당첨자가 정해지기 전에 '
                            '추첨을 취소하면 돌려줍니다. 포인트가 모자라면 신청할 수 없습니다.'),
              ])),
        const _Line('신청 조건', required: true, child: SizedBox.shrink()),
        for (var i = 0; i < conditions.length; i += perLine)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Row(children: [
              conditions[i],
              if (perLine == 2) ...[
                const SizedBox(width: 12),
                i + 1 < conditions.length ? conditions[i + 1] : const Spacer(),
              ],
            ]),
          ),
        Align(
            alignment: Alignment.centerLeft,
            child:
                OutlinedButton(onPressed: _preview, child: const Text('미리보기'))),
        Row(children: [
          const Flexible(
              child: FormHelp('신청한 회원이 생기거나 사이트가 정한 시간이 지나면 수정할 수 없습니다.')),
          NoteButton(
              about: '올린 뒤',
              note: '올린 추첨은 수정할 수 없게 된 뒤에도 취소할 수 있습니다. '
                  '${_ladder ? '신청한 사람의 닉네임은 고른 자리에 바로 보이고, 결과는 사다리를 탄 뒤에 보입니다. ' : _method == 'FIRST_COME' ? '신청한 사람의 닉네임은 신청하는 순간 글에 순서대로 보입니다. 주소 같은 정보는 쪽지로 주고받으세요. ' : '누가 신청했는지는 아무에게도 보이지 않고, 당첨자만 글에 닉네임이 보이고 알림을 받습니다. 주소 같은 정보는 쪽지로 주고받으세요. '}'
                  '내가 차단한 회원은 신청할 수 없습니다. '
                  '신청 조건은 하나 이상 넣고, 빈 칸은 조건이 아닙니다.'),
        ]),
      ],
    );
  }
}

/// 글자를 크게 쓰는 폰에서는 이름과 칸의 자리도 함께 넓어집니다.
double _room(BuildContext context, double width) =>
    width * (MediaQuery.textScalerOf(context).scale(14) / 14).clamp(1, 1.6);

/// 한 줄: 앞에 이름, 뒤에 칸.
class _Line extends StatelessWidget {
  const _Line(this.name, {required this.child, this.required = false});

  final String name;
  final bool required;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: _room(context, 88),
            alignment: Alignment.topLeft,
            padding: const EdgeInsets.only(top: 12, bottom: 4, right: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: DefaultTextStyle.merge(
                style: Theme.of(context).textTheme.titleSmall,
                child: required ? RequiredLabel(name) : Text(name),
              ),
            ),
          ),
          Expanded(child: child),
        ]),
      );
}
