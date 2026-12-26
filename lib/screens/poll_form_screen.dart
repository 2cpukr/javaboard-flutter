import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/request_key.dart';
import '../widgets/form_parts.dart';
import '../widgets/required_mark.dart';

/// 투표 만들기·수정(웹의 투표 만들기 화면과 같은 칸). 참여한 회원이 있으면 마감 일시만 바꿀 수 있습니다.
/// 저장하면 서버의 답(`message`, `state`)을 돌려주며 닫힙니다.
class PollFormScreen extends StatefulWidget {
  const PollFormScreen(
      {super.key, required this.api, required this.articlePath, this.editing});

  final ApiClient api;
  final String articlePath;

  /// 고칠 때의 값(`GET .../poll/form`: form, locked). 없으면 새 투표.
  final Map<String, dynamic>? editing;

  /// 고칠 값을 받아 화면을 엽니다.
  static Future<Map<String, dynamic>?> open(
      BuildContext context, ApiClient api, String articlePath,
      {bool edit = false}) async {
    final editing = edit
        ? await api.get('$articlePath/poll/form') as Map<String, dynamic>
        : null;
    if (!context.mounted) return null;
    return Navigator.of(context).push(MaterialPageRoute(
        builder: (_) => PollFormScreen(
            api: api, articlePath: articlePath, editing: editing)));
  }

  @override
  State<PollFormScreen> createState() => _PollFormScreenState();
}

class _PollFormScreenState extends State<PollFormScreen> {
  static const _maxOptions = 10;
  static const _visibilities = [
    ('ALWAYS', '즉시 공개', '투표 전에도 누구나 결과를 볼 수 있습니다.'),
    ('AFTER_VOTE', '투표 참여 후 공개', '투표한 회원만 결과를 볼 수 있고, 마감 후에는 누구나 볼 수 있습니다.'),
    ('AFTER_CLOSE', '마감 후 공개', '마감 전에는 누구도 결과를 볼 수 없습니다.'),
  ];

  late final Map<String, dynamic> _form =
      ((widget.editing?['form'] as Map?) ?? const {}).cast<String, dynamic>();
  late final bool _locked = widget.editing?['locked'] == true;

  late final _title = TextEditingController(text: '${_form['title'] ?? ''}');
  late final _startsAt =
      TextEditingController(text: '${_form['startsAt'] ?? ''}');
  late final _endsAt = TextEditingController(text: '${_form['endsAt'] ?? ''}');
  late final List<TextEditingController> _options = [
    for (final option in (_form['options'] as List?) ?? const [])
      if ('${option ?? ''}'.trim().isNotEmpty)
        TextEditingController(text: '$option'),
  ];
  late bool _multiple = _form['multiple'] == true;
  late int _maxChoices = (_form['maxChoices'] as num?)?.toInt() ?? 2;
  late String _visibility =
      (_form['resultVisibility'] as String?) ?? 'AFTER_VOTE';
  bool _touched = false;
  final _once = RequestKey();

  bool get _editing => widget.editing != null;

  @override
  void initState() {
    super.initState();
    while (_options.length < 2) {
      _options.add(TextEditingController());
    }
    for (final field in [_title, ..._options]) {
      field.addListener(_touch);
    }
  }

  void _touch() => _touched = true;

  @override
  void dispose() {
    for (final field in [_title, _startsAt, _endsAt, ..._options]) {
      field.dispose();
    }
    super.dispose();
  }

  void _addOption() => setState(() {
        _options.add(TextEditingController()..addListener(_touch));
      });

  void _removeOption(int index) => setState(() {
        _touched = true;
        _options.removeAt(index).dispose();
      });

  Future<Object?> _send() {
    final options = [
      for (final option in _options)
        if (option.text.trim().isNotEmpty) option.text.trim(),
    ];
    if (!_locked) {
      if (_title.text.trim().isEmpty) throw FormProblem('투표 제목을 입력해 주세요.');
      if (options.length < 2) throw FormProblem('투표 항목을 2개 이상 입력해 주세요.');
    }
    if (_endsAt.text.isEmpty) throw FormProblem('마감 일시를 골라 주세요.');
    final body = {
      'title': _title.text.trim(),
      'startsAt': _startsAt.text,
      'endsAt': _endsAt.text,
      'options': options,
      'multiple': _multiple,
      if (_multiple) 'maxChoices': _maxChoices,
      'resultVisibility': _visibility,
      // 고칠 값을 받은 뒤 다른 곳에서 투표가 바뀌었으면 서버가 저장하지 않고 알립니다.
      if (_form['shown'] case final shown?) 'shown': shown,
    };
    final path = '${widget.articlePath}/poll';
    return _editing
        ? widget.api.put(path, body)
        : widget.api.postOnce(_once, path, body);
  }

  @override
  Widget build(BuildContext context) => FormPage(
        title: _editing ? '투표 수정' : '투표 만들기',
        action: _editing ? '수정' : '만들기',
        changed: () => _touched,
        send: () async => _send(),
        children: [
          if (_locked)
            ..._lockedSummary()
          else ...[
            TextField(
              controller: _title,
              maxLength: 100,
              decoration: const InputDecoration(
                  label: RequiredLabel('투표 제목'), counterText: ''),
            ),
            const SizedBox(height: 12),
            DateTimeField(
                controller: _startsAt,
                label: '시작 일시',
                help: '비우면 지금부터 시작합니다.',
                onChanged: _touch),
          ],
          const SizedBox(height: 12),
          DateTimeField(
              controller: _endsAt,
              label: '마감 일시',
              required: true,
              help: '투표 기간은 최대 1년입니다. 마감 후에는 수정할 수 없습니다.',
              onChanged: _touch),
          if (!_locked) ...[
            const FormHeading('투표 항목',
                required: true, help: '2~$_maxOptions개, 빈 칸은 빠집니다.'),
            for (var i = 0; i < _options.length; i++)
              TextField(
                key: ObjectKey(_options[i]),
                controller: _options[i],
                maxLength: 100,
                decoration: InputDecoration(
                  labelText: '항목 ${i + 1}',
                  counterText: '',
                  suffixIcon: _options.length > 2
                      ? IconButton(
                          tooltip: '항목 ${i + 1} 빼기',
                          icon: const Icon(Icons.close),
                          onPressed: () => _removeOption(i))
                      : null,
                ),
              ),
            if (_options.length < _maxOptions)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                    onPressed: _addOption,
                    icon: const Icon(Icons.add),
                    label: const Text('항목 더하기')),
              ),
            const FormHeading('투표 방법'),
            ChoiceRows<bool>(
              choices: const [(false, '1개만 선택', null), (true, '여러 개 선택', null)],
              value: _multiple,
              onChanged: (v) => setState(() {
                _touched = true;
                _multiple = v;
              }),
            ),
            if (_multiple)
              Row(children: [
                const Text('최대'),
                const SizedBox(width: 12),
                DropdownButton<int>(
                  value: _maxChoices.clamp(2, _maxOptions),
                  items: [
                    for (var n = 2; n <= _maxOptions; n++)
                      DropdownMenuItem(value: n, child: Text('$n개')),
                  ],
                  onChanged: (n) => setState(() {
                    _touched = true;
                    _maxChoices = n ?? 2;
                  }),
                ),
              ]),
            const FormHeading('결과 공개', required: true),
            ChoiceRows<String>(
              choices: _visibilities,
              value: _visibility,
              onChanged: (v) => setState(() {
                _touched = true;
                _visibility = v;
              }),
            ),
            const SizedBox(height: 12),
            const FormHelp('투표는 무기명입니다. 누가 어떤 항목을 골랐는지는 아무에게도 보이지 않고, '
                '한 번 투표하면 바꿀 수 없습니다. 참여한 회원이 생기면 마감 일시만 바꿀 수 있습니다.'),
          ],
          const RequiredNote(),
        ],
      );

  List<Widget> _lockedSummary() => [
        const Text('참여한 회원이 있어 마감 일시만 바꿀 수 있습니다.'),
        const SizedBox(height: 12),
        Text('제목: ${_title.text}'),
        Text('항목: ${_options.map((o) => o.text).join(', ')}'),
        Text('투표 방법: ${_multiple ? '최대 $_maxChoices개 선택' : '1개 선택'}'),
        Text(
            '결과 공개: ${_visibilities.where((v) => v.$1 == _visibility).firstOrNull?.$2 ?? ''}'),
      ];
}
