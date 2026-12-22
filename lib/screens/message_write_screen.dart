import 'package:flutter/material.dart';

import '../api/request_key.dart';
import '../auth/session.dart';
import '../widgets/required_mark.dart';

/// 쪽지 쓰기. 받는 사람은 닉네임으로 적습니다(여러 명은 쉼표로).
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
        _to.text = ((json['recipients'] as List?) ?? const []).join(', ');
        _title.text = (json['title'] as String?) ?? '';
        _notice = (json['notice'] as String?) ?? '';
        _maxRecipients = (json['maxRecipients'] as num?)?.toInt() ?? 10;
      });
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    }
  }

  final _once = RequestKey();

  Future<void> _send() async {
    final recipients = _to.text
        .split(',')
        .map((name) => name.trim())
        .where((name) => name.isNotEmpty)
        .toList();
    if (recipients.isEmpty ||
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
        'recipients': recipients,
        'title': _title.text.trim(),
        'content': _content.text,
      });
      if (mounted) Navigator.of(context).pop(true);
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
          TextField(
            controller: _to,
            decoration: InputDecoration(
              label: const RequiredLabel('받는 사람 (닉네임)'),
              helperText: '여러 명은 쉼표로 나눕니다. 최대 $_maxRecipients명',
            ),
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _title,
            decoration: const InputDecoration(labelText: '제목'),
            textInputAction: TextInputAction.next,
          ),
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
