import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/article_body.dart';
import '../widgets/member_blocks.dart';
import '../widgets/no_seconds.dart';
import '../widgets/paged_list.dart';
import '../widgets/report_dialog.dart';
import 'message_write_screen.dart';

/// 쪽지 한 통 읽기. 답장, 보관, 삭제, 신고, 보낸 회원 차단(차단 조건을 채울 때만)을 할
/// 수 있습니다.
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
                  session: widget.session, to: name, replyTo: widget.id)));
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
        case 'report':
          await showReportDialog(
              context, api, '/api/v1/messages/${widget.id}/report');
        case 'block':
          if (name == null) return;
          final cost = (await BlockCheck.load(widget.session)).cost;
          if (!mounted || !await confirmBlock(context, name, cost)) return;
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
                if (message['reportable'] == true)
                  const PopupMenuItem(value: 'report', child: Text('신고')),
                if (message['blockable'] == true)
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
                      '${noSeconds(message['sentAt'])}'
                      '${received ? '' : message['readAt'] == null ? ' · 아직 읽지 않음' : ' · 읽음 ${noSeconds(message['readAt'])}'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Divider(height: 32),
                    SelectableText((message['content'] as String?) ?? '',
                        style: theme.textTheme.bodyLarge),
                    if (message['mailingUrl'] != null) ...[
                      const SizedBox(height: 16),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
                            onPressed: () => openLink(widget.session.api,
                                message['mailingUrl'] as String),
                            icon: const Icon(Icons.open_in_new, size: 18),
                            label: Text(message['notice'] == true
                                ? '웹에서 보기'
                                : '웹에서 보기 · 수신거부')),
                      ),
                    ],
                    if (site) ...[
                      const Divider(height: 32),
                      Text('사이트에서 보낸 쪽지라 답장할 수 없습니다.',
                          style: theme.textTheme.bodySmall),
                    ],
                  ],
                ),
    );
  }
}
