import 'package:flutter/material.dart';

import '../api/request_key.dart';
import '../auth/session.dart';
import '../widgets/error_bar.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';

/// 쪽지 쓰기. 받는 사람은 닉네임을 한 명씩 확인해 넣거나 최근 주고받은 회원에서 고릅니다.
/// 닉네임 메뉴에서 오면 [toKey](회원 공개 ID), 답장이면 [to](보낸 회원)와 [replyTo](쪽지 번호)를 줍니다.
class MessageWriteScreen extends StatefulWidget {
  const MessageWriteScreen(
      {super.key, required this.session, this.to, this.toKey, this.replyTo});

  final Session session;
  final String? to;
  final String? toKey;
  final int? replyTo;

  @override
  State<MessageWriteScreen> createState() => _MessageWriteScreenState();
}

class _MessageWriteScreenState extends State<MessageWriteScreen> {
  final _to = TextEditingController();
  final _title = TextEditingController();
  final _content = TextEditingController();
  final _toFocus = FocusNode();
  final _titleFocus = FocusNode();
  final _contentFocus = FocusNode();
  String _notice = '';
  int _maxRecipients = 10;
  late final _names = [if (widget.to case final to?) to];
  List<String> _recent = const [];

  /// 답장일 때 넣을 수 있는 바로 앞 쪽지(서버가 만든 글).
  String _quote = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    for (final field in [_title, _content]) {
      field.addListener(() => setState(() {}));
    }
    _toFocus.addListener(_toFocusChanged);
    _prepare();
  }

  @override
  void dispose() {
    _to.dispose();
    _title.dispose();
    _content.dispose();
    _toFocus.dispose();
    _titleFocus.dispose();
    _contentFocus.dispose();
    super.dispose();
  }

  /// 적던 닉네임은 다른 칸으로 가면 바로 확인합니다(웹과 같음). 없는 닉네임을 내용까지 다 쓴 뒤에야
  /// 알지 않게 합니다.
  void _toFocusChanged() {
    setState(() {});
    if (!_toFocus.hasFocus) _addTyped();
  }

  /// 받는 사람·답장 제목·안내 문구를 서버에서 받습니다. 실패해도 그대로 쓸 수 있습니다.
  Future<void> _prepare() async {
    final query = {
      if (widget.to != null) 'to': widget.to!,
      if (widget.toKey != null) 'toKey': widget.toKey!,
      if (widget.replyTo != null) 'reply': '${widget.replyTo}',
    };
    try {
      final json = await widget.session.api.get(
          Uri(path: '/api/v1/messages/compose', queryParameters: query)
              .toString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        for (final name
            in ((json['recipients'] as List?) ?? const []).cast<String>()) {
          if (!_names.contains(name)) _names.add(name);
        }
        _recent = ((json['recent'] as List?) ?? const []).cast();
        _quote = (json['quote'] as String?) ?? '';
        _start = (json['title'] as String?) ?? '';
        // 느린 서버의 답이 그새 쓴 제목을 지우지 않게 합니다.
        if (_title.text.isEmpty) _title.text = _start;
        _notice = (json['notice'] as String?) ?? '';
        _maxRecipients = (json['maxRecipients'] as num?)?.toInt() ?? 10;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  final _once = RequestKey();

  bool get _quoted => _quote.isNotEmpty && _content.text.contains(_quote);

  /// 받은 쪽지의 내용을 내 글 아래에 넣습니다. 커서는 내 글 끝에 둡니다(웹과 같음).
  void _putQuote() {
    final at = _content.text.length;
    _content.value = TextEditingValue(
        text: '${_content.text}$_quote',
        selection: TextSelection.collapsed(offset: at));
  }

  /// 열 때의 제목. 이것과 다르거나 내용이 있으면 쓰던 쪽지가 있는 것입니다.
  String _start = '';

  bool get _typed =>
      _content.text.trim().isNotEmpty || _title.text.trim() != _start.trim();

  Future<void> _leave() async {
    if (await confirm(context, '쓰던 쪽지를 버릴까요?', action: '버리기', keep: '계속 쓰기') &&
        mounted) {
      Navigator.of(context).pop();
    }
  }

  /// 받는 사람에 넣습니다. 이미 있거나 자리가 없으면 이유를 보이고 false.
  bool _add(String name) {
    final refused = _names.contains(name)
        ? '$name님은 이미 추가했습니다.'
        : _names.length >= _maxRecipients
            ? '받는 사람은 한 번에 $_maxRecipients명까지 지정할 수 있습니다.'
            : null;
    setState(() {
      _error = refused;
      if (refused == null) _names.add(name);
    });
    return refused == null;
  }

  /// 최근 주고받은 회원에서 고릅니다. 그 이름을 적던 중이었으면 적던 글자는 지웁니다.
  void _pickRecent(String name) {
    final typed = _to.text.trim().toLowerCase();
    if (_add(name) && name.toLowerCase().contains(typed)) _to.clear();
  }

  /// 적은 닉네임이 쪽지를 받을 수 있는지 서버에 묻고 넣습니다. 빈 칸이면 그대로 둡니다.
  Future<bool> _addTyped() async {
    final typed = _to.text.trim();
    if (typed.isEmpty) return true;
    try {
      final answer = await widget.session.api.get(
          '/api/v1/messages/recipients/check?nickname=${Uri.encodeQueryComponent(typed)}');
      if (!mounted) return false;
      // 그새 이미 들어갔거나(칸을 나가자마자 보내기, 최근 회원에서 고르기) 고쳐 적었으면 이 답은 버립니다.
      final now = _to.text.trim();
      if (now != typed) return now.isEmpty;
      if (answer['available'] != true) {
        setState(() => _error = '$typed: 쪽지를 받을 수 없는 회원입니다.');
        return false;
      }
      if (!_add((answer['nickname'] as String?) ?? typed)) return false;
      _to.clear();
      return true;
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
      return false;
    }
  }

  /// 자판의 "다음": 적은 닉네임을 넣고 제목으로 갑니다. 넣지 못하면 고칠 수 있게 그 칸에 남습니다.
  /// 확인하는 동안 다른 칸으로 옮겨 갔으면 그 칸에 둡니다.
  Future<void> _next() async {
    if (await _addTyped() && mounted && _toFocus.hasFocus) {
      _titleFocus.requestFocus();
    }
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await _addTyped() || !mounted) return;
      final empty = [
        if (_names.isEmpty) '받는 사람',
        if (_title.text.trim().isEmpty) '제목',
        if (_content.text.trim().isEmpty) '내용',
      ];
      if (empty.isNotEmpty) {
        setState(() => _error = '${empty.join(', ')}을 입력해 주세요.');
        return;
      }
      await widget.session.api.postOnce(_once, '/api/v1/messages', {
        'recipients': _names,
        'title': _title.text.trim(),
        'content': _content.text,
      });
      if (mounted) {
        toast(context, '쪽지 ${_names.length}통을 보냈습니다.');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final max = widget.session.maxMessageLength;
    final length = _content.text.length;
    final answer = widget.replyTo != null && _names.isNotEmpty;
    return PopScope(
      canPop: _busy || !_typed,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.replyTo != null ? '답장' : '쪽지 쓰기'),
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: FilledButton(
                  onPressed: _busy ? null : _send, child: const Text('보내기')),
            ),
          ],
        ),
        body: Column(children: [
          // 보내기 버튼 바로 아래에 두어 자판이 올라와 있어도 보입니다.
          if (_error != null) ErrorBar(_error!),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                if (answer)
                  Text.rich(TextSpan(children: [
                    TextSpan(text: '받는 사람  ', style: theme.textTheme.bodySmall),
                    TextSpan(
                        text: _names.join(', '),
                        style: theme.textTheme.bodyLarge),
                  ]))
                else
                  ..._recipients(theme),
                const SizedBox(height: 12),
                TextField(
                  controller: _title,
                  focusNode: _titleFocus,
                  decoration: const InputDecoration(label: RequiredLabel('제목')),
                  textInputAction: TextInputAction.next,
                  // 사이에 있는 "이전 내용 가져오기"로 가지 않고 바로 내용으로.
                  onEditingComplete: _contentFocus.requestFocus,
                ),
                if (_quote.isNotEmpty)
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton(
                      onPressed: _quoted ? null : _putQuote,
                      child: const Text('이전 내용 가져오기'),
                    ),
                  )
                else
                  const SizedBox(height: 12),
                TextField(
                  controller: _content,
                  focusNode: _contentFocus,
                  minLines: 8,
                  maxLines: null,
                  decoration: InputDecoration(
                    label: const RequiredLabel('내용'),
                    alignLabelWithHint: true,
                    border: const OutlineInputBorder(),
                    counterText: max > 0 ? '$length / $max' : null,
                    counterStyle: max > 0 && length > max
                        ? TextStyle(color: theme.colorScheme.error)
                        : null,
                  ),
                ),
                if (_notice.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_notice, style: theme.textTheme.bodySmall),
                  ),
                const RequiredNote(),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  /// 새 쪽지의 받는 사람: 고른 회원이 칸 안에 이름표로 들어가고 그 뒤에 닉네임을 적습니다(웹과 같음).
  /// 회원의 이름을 눌러 왔으면 누구에게 쓸지 정해진 것이라 최근 주고받은 회원은 보이지 않습니다.
  List<Widget> _recipients(ThemeData theme) {
    final recent = [
      if (widget.toKey == null)
        for (final name in _recent)
          if (!_names.contains(name)) name
    ];
    return [
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: _toFocus.requestFocus,
        child: InputDecorator(
          isFocused: _toFocus.hasFocus,
          isEmpty: _names.isEmpty && _to.text.isEmpty,
          // 이름표와 칸은 누르기 쉽게 이미 높이가 48이라 위아래를 더 띄우지 않습니다.
          decoration: const InputDecoration(
              contentPadding: EdgeInsets.zero,
              label: ExcludeSemantics(child: RequiredLabel('받는 사람'))),
          child: Wrap(
            spacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              for (final name in _names)
                InputChip(
                  label: Text(name),
                  deleteButtonTooltipMessage: '$name 빼기',
                  onDeleted: () => setState(() => _names.remove(name)),
                ),
              IntrinsicWidth(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 80),
                  child: Semantics(
                    label: '받는 사람 닉네임 (필수)',
                    hint: '한 번에 $_maxRecipients명까지, 서로 보이지 않습니다.',
                    child: TextField(
                      controller: _to,
                      focusNode: _toFocus,
                      decoration: const InputDecoration(
                          border: InputBorder.none,
                          isDense: true,
                          contentPadding: EdgeInsets.symmetric(vertical: 12)),
                      textInputAction: TextInputAction.next,
                      // 고쳐 적기 시작하면 앞의 오류를 치웁니다.
                      onChanged: (_) => setState(() => _error = null),
                      onEditingComplete: _to.clearComposing,
                      onSubmitted: (_) => _next(),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      if (recent.isNotEmpty) ...[
        const SizedBox(height: 12),
        Text('최근 주고받은 회원', style: theme.textTheme.bodySmall),
        Wrap(spacing: 8, children: [
          for (final name in recent)
            ActionChip(
              avatar: const Icon(Icons.add, size: 16),
              label: Text(name),
              onPressed: () => _pickRecent(name),
            ),
        ]),
      ],
    ];
  }
}
