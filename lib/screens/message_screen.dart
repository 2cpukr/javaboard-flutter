import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';
import 'message_write_screen.dart';

/// 쪽지 한 통 읽기. 답장, 보관, 삭제, 보낸 회원 차단을 할 수 있습니다.
class MessageScreen extends StatefulWidget {
  const MessageScreen({super.key, required this.session, required this.id});

  final Session session;
  final int id;

  @override
  State<MessageScreen> createState() => _MessageScreenState();
}

class _MessageScreenState extends State<MessageScreen> {
  Map<String, dynamic>? _message;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json = await widget.session.api.get('/api/v1/messages/${widget.id}')
          as Map<String, dynamic>;
      if (mounted) setState(() => _message = json);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _do(String action) async {
    final api = widget.session.api;
    final message = _message!;
    final name = message['counterpartNickname'] as String?;
    try {
      switch (action) {
        case 'answer':
          await Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => MessageWriteScreen(
                  session: widget.session, replyTo: widget.id)));
        case 'keep':
          await api.post('/api/v1/messages/keep', {
            'ids': [widget.id],
            'keep': message['kept'] != true,
          });
          await _load();
          if (mounted) {
            toast(context,
                message['kept'] == true ? '보관을 풀었습니다.' : '보관함에 넣었습니다.');
          }
        case 'delete':
          if (!await confirm(context, '이 쪽지를 지울까요? 상대의 쪽지함에는 남습니다.')) return;
          await api.delete('/api/v1/messages/${widget.id}');
          if (mounted) Navigator.of(context).pop();
        case 'block':
          if (name == null ||
              !await confirm(
                  context, '$name님을 차단할까요? 이 회원의 쪽지를 받지 않고 글·댓글 내용이 가려집니다.',
                  action: '차단')) {
            return;
          }
          await api.post('/api/v1/messages/blocks', {'nickname': name});
          await _load();
          if (mounted) toast(context, '차단했습니다.');
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final message = _message;
    final received = message?['box'] == 'inbox';
    final site = message?['fromSite'] == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('쪽지'),
        actions: [
          if (message != null)
            PopupMenuButton<String>(
              tooltip: '쪽지 메뉴',
              onSelected: _do,
              itemBuilder: (_) => [
                PopupMenuItem(
                    value: 'keep',
                    child: Text(message['kept'] == true ? '보관 풀기' : '보관하기')),
                const PopupMenuItem(value: 'delete', child: Text('삭제')),
                if (received &&
                    !site &&
                    message['toSelf'] != true &&
                    message['counterpartNickname'] != null &&
                    message['counterpartBlocked'] != true)
                  const PopupMenuItem(value: 'block', child: Text('이 회원 차단')),
              ],
            ),
        ],
      ),
      bottomNavigationBar:
          message != null && message['canAnswer'] == true && !site
              ? SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: FilledButton.icon(
                      onPressed: () => _do('answer'),
                      icon: const Icon(Icons.reply),
                      label: const Text('답장'),
                    ),
                  ),
                )
              : null,
      body: _error != null
          ? Center(
              child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('$_error', textAlign: TextAlign.center),
            ))
          : message == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text((message['title'] as String?) ?? '',
                        style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      '${received ? '보낸 사람' : '받는 사람'}: ${message['counterpart'] ?? ''}'
                      '${message['counterpartBlocked'] == true ? ' (차단함)' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      '${message['sentAt'] ?? ''}'
                      '${received ? '' : message['readAt'] == null ? ' · 아직 읽지 않음' : ' · 읽음 ${message['readAt']}'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Divider(height: 32),
                    SelectableText((message['content'] as String?) ?? '',
                        style: theme.textTheme.bodyLarge),
                  ],
                ),
    );
  }
}
