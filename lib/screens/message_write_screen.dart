import 'package:flutter/material.dart';

import '../api/request_key.dart';
import '../auth/session.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';

/// 쪽지 쓰기. 받는 사람은 닉네임을 한 명씩 확인해 넣거나 최근 주고받은 회원에서 고릅니다.
/// 닉네임 메뉴에서 오면 [toKey](회원 공개 ID), 답장이면 [replyTo](쪽지 번호)를 줍니다.
class MessageWriteScreen extends StatefulWidget {
  const MessageWriteScreen(
      {super.key, required this.session, this.toKey, this.replyTo});

  final Session session;
  final String? toKey;
  final int? replyTo;

  @override
  State<MessageWriteScreen> createState() => _MessageWriteScreenState();
}

class _MessageWriteScreenState extends State<MessageWriteScreen> {
  final _to = TextEditingController();
  final _title = TextEditingController();
  final _content = TextEditingController();
  String _notice = '';
  int _maxRecipients = 10;
  int _dailyLimit = 0;
  final _names = <String>[];
  List<String> _recent = const [];

  /// 답장일 때 넣을 수 있는 바로 앞 쪽지(서버가 만든 글).
  String _quote = '';
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _content.addListener(() => setState(() {}));
    _prepare();
  }

  @override
  void dispose() {
    _to.dispose();
    _title.dispose();
    _content.dispose();
    super.dispose();
  }

  /// 받는 사람·답장 제목·안내 문구를 서버에서 받습니다. 실패해도 빈 칸으로 쓸 수 있습니다.
  Future<void> _prepare() async {
    final query = {
      if (widget.toKey != null) 'toKey': widget.toKey!,
      if (widget.replyTo != null) 'reply': '${widget.replyTo}',
    };
    try {
      final json = await widget.session.api.get(
          Uri(path: '/api/v1/messages/compose', queryParameters: query)
              .toString()) as Map<String, dynamic>;
      if (!mounted) return;
      setState(() {
        _names
          ..clear()
          ..addAll(((json['recipients'] as List?) ?? const []).cast());
        _recent = ((json['recent'] as List?) ?? const []).cast();
        _quote = (json['quote'] as String?) ?? '';
        _dailyLimit = (json['dailyLimit'] as num?)?.toInt() ?? 0;
        _title.text = (json['title'] as String?) ?? '';
        _notice = (json['notice'] as String?) ?? '';
        _maxRecipients = (json['maxRecipients'] as num?)?.toInt() ?? 10;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  final _once = RequestKey();

  bool get _quoted => _quote.isNotEmpty && _content.text.contains(_quote);

  void _toggleQuote() {
    final text = _content.text;
    _content.text = _quoted ? text.replaceFirst(_quote, '') : '$text$_quote';
    _content.selection = TextSelection.collapsed(
        offset: _quoted ? _content.text.indexOf(_quote) : _content.text.length);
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

  /// 적은 닉네임이 쪽지를 받을 수 있는지 서버에 묻고 넣습니다. 빈 칸이면 그대로 둡니다.
  Future<bool> _addTyped() async {
    final typed = _to.text.trim();
    if (typed.isEmpty) return true;
    setState(() => _busy = true);
    try {
      final answer = await widget.session.api.get(
          '/api/v1/messages/recipients/check?nickname=${Uri.encodeQueryComponent(typed)}');
      if (!mounted) return false;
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
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _send() async {
    if (!await _addTyped() || !mounted) return;
    if (_names.isEmpty ||
        _title.text.trim().isEmpty ||
        _content.text.trim().isEmpty) {
      setState(() => _error = '받는 사람, 제목, 내용을 입력해 주세요.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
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
    return Scaffold(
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
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (_names.isNotEmpty)
            Wrap(spacing: 8, children: [
              for (final name in _names)
                InputChip(
                  label: Text(name),
                  deleteButtonTooltipMessage: '$name 빼기',
                  onDeleted: () => setState(() => _names.remove(name)),
                ),
            ]),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Expanded(
              child: TextField(
                controller: _to,
                decoration: InputDecoration(
                  label: const RequiredLabel('받는 사람 (닉네임)'),
                  helperText: '한 번에 $_maxRecipients명까지, 서로 보이지 않습니다.',
                ),
                textInputAction: TextInputAction.done,
                onSubmitted: (_) => _addTyped(),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 8, left: 8),
              child: OutlinedButton(
                  onPressed: _busy ? null : _addTyped, child: const Text('추가')),
            ),
          ]),
          if (_recent.any((name) => !_names.contains(name))) ...[
            const SizedBox(height: 12),
            Text('최근 주고받은 회원', style: theme.textTheme.bodySmall),
            Wrap(spacing: 8, children: [
              for (final name in _recent)
                if (!_names.contains(name))
                  ActionChip(
                    avatar: const Icon(Icons.add, size: 16),
                    label: Text(name),
                    onPressed: () => _add(name),
                  ),
            ]),
          ],
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: const InputDecoration(label: RequiredLabel('제목')),
            textInputAction: TextInputAction.next,
          ),
          if (_quote.isNotEmpty)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _toggleQuote,
                icon: Icon(_quoted ? Icons.close : Icons.format_quote),
                label: Text(_quoted ? '이전 내용 빼기' : '이전 내용 넣기'),
              ),
            )
          else
            const SizedBox(height: 12),
          TextField(
            controller: _content,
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
          if (_dailyLimit > 0)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('24시간에 $_dailyLimit통까지 보낼 수 있습니다(받는 사람마다 1통).',
                  style: theme.textTheme.bodySmall),
            ),
          if (_notice.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_notice, style: theme.textTheme.bodySmall),
            ),
          const RequiredNote(),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
        ],
      ),
    );
  }
}
