import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_body.dart';
import '../member/member_blocks.dart';
import '../photo/auth_image.dart';
import '../report/report_dialog.dart';
import '../widgets/confirm.dart';
import '../widgets/open_failure.dart';
import '../widgets/shown_values.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'message_write_screen.dart';

/// 쪽지 한 통 읽기. 아래 버튼으로 삭제·보관·답장, ⋮에서 신고와 보낸 회원 차단(차단 조건을 채울 때만)을
/// 합니다.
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
    if (_error != null) setState(() => _error = null);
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
          final keep = message['kept'] != true;
          await api.post('/api/v1/messages/keep', {
            'ids': [widget.id],
            'keep': keep,
          });
          if (!mounted) return;
          setState(() => _message = {...message, 'kept': keep});
          toast(context, keep ? '보관했습니다.' : '보관을 해제했습니다.');
        case 'delete':
          if (!await confirm(context, '이 쪽지를 삭제할까요? 상대의 쪽지함에는 남습니다.')) return;
          await api.delete('/api/v1/messages/${widget.id}');
          if (!mounted) return;
          toast(context, '쪽지를 지웠습니다.');
          Navigator.of(context).pop();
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
    final reportable = message?['reportable'] == true;
    final blockable = message?['blockable'] == true;
    return Scaffold(
      appBar: AppBar(
        title: const Text('쪽지'),
        actions: [
          if (reportable || blockable)
            PopupMenuButton<String>(
              tooltip: '쪽지 메뉴',
              onSelected: _do,
              itemBuilder: (_) => [
                if (reportable)
                  const PopupMenuItem(value: 'report', child: Text('신고')),
                if (blockable)
                  const PopupMenuItem(value: 'block', child: Text('차단')),
              ],
            ),
        ],
      ),
      bottomNavigationBar: message == null
          ? null
          : _Buttons(
              kept: message['kept'] == true,
              canAnswer: message['canAnswer'] == true && !site,
              onPressed: _do),
      body: _error != null
          ? Center(child: OpenFailure(_error!, onRetry: _load))
          : message == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    WordText((message['title'] as String?) ?? '',
                        style: theme.textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Text(
                      '${received ? '보낸 사람' : '받는 사람'}: ${message['counterpart'] ?? ''}'
                      '${message['counterpartBlocked'] == true ? ' (차단함)' : ''}',
                      style: theme.textTheme.bodySmall,
                    ),
                    Text(
                      '${noSeconds(message['sentAt'])}'
                      '${received ? '' : message['readAt'] == null ? '   아직 읽지 않음' : '   읽음 ${noSeconds(message['readAt'])}'}',
                      style: theme.textTheme.bodySmall,
                    ),
                    const Divider(height: 32),
                    SelectableText((message['content'] as String?) ?? '',
                        style: theme.textTheme.bodyLarge),
                    // 글 속 사진처럼 바로 보이고, 누르면 화면 가득.
                    for (final photo
                        in ((message['photos'] as List?) ?? const [])
                            .cast<Map<String, dynamic>>())
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: TapPhoto('${photo['url']}',
                            api: widget.session.api,
                            label: '${photo['name']}',
                            size: photoSize(photo['width'], photo['height'])),
                      ),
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
                                : '웹에서 보기, 수신거부')),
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

/// 쪽지 아래의 버튼: 자주 쓰는 것이 오른쪽 끝에 오게 삭제, 보관, 답장(웹과 같은 순서).
class _Buttons extends StatelessWidget {
  const _Buttons(
      {required this.kept, required this.canAnswer, required this.onPressed});

  final bool kept;
  final bool canAnswer;
  final ValueChanged<String> onPressed;

  @override
  Widget build(BuildContext context) {
    final others = [
      for (final (action, label) in [
        ('delete', '삭제'),
        ('keep', kept ? '보관 해제' : '보관'),
      ])
        OutlinedButton(
            style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 18)),
            onPressed: () => onPressed(action),
            child: Text(label)),
    ];
    final answer = FilledButton.icon(
        onPressed: () => onPressed('answer'),
        icon: const Icon(Icons.reply),
        label: const Text('답장'));
    // 글자를 많이 키우면 한 줄에 들어가지 않아 답장을 위에 따로 둡니다.
    final large = MediaQuery.textScalerOf(context).scale(1) > 1.3;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            if (canAnswer && large) answer,
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              spacing: 8,
              children: [
                for (final button in others)
                  large ? Expanded(child: button) : button,
                if (canAnswer && !large) Expanded(child: answer),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
