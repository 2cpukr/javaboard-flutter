import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/member_blocks.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';
import '../widgets/toast.dart';

/// 차단(웹의 /my/blocks와 같음): 차단한 회원 목록과 풀기, 그 아래에 켜진 차단 규칙과 조건을
/// 채우면 닉네임으로 차단. 차단 기능이 꺼져도 이미 차단한 회원은 풀 수 있습니다.
class BlocksScreen extends StatefulWidget {
  const BlocksScreen({super.key, required this.session});

  final Session session;

  @override
  State<BlocksScreen> createState() => _BlocksScreenState();
}

class _BlocksScreenState extends State<BlocksScreen> {
  final _nickname = TextEditingController();
  final _reason = TextEditingController();
  List<Map<String, dynamic>>? _blocks;
  BlockCheck? _check;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _loadCheck();
    _load();
  }

  Future<void> _load() {
    if (_error != null) setState(() => _error = null);
    return _run(() => widget.session.api.get('/api/v1/messages/blocks'));
  }

  @override
  void dispose() {
    _nickname.dispose();
    _reason.dispose();
    super.dispose();
  }

  /// 지금 차단할 수 있는지와 규칙을 다시 묻습니다(차단하면 횟수·포인트가 바뀜).
  Future<void> _loadCheck() async {
    final check = await BlockCheck.load(widget.session);
    if (mounted) setState(() => _check = check);
  }

  /// 차단 목록을 주는 요청을 보내고 화면을 바꿉니다.
  Future<void> _run(Future<dynamic> Function() request) async {
    try {
      final json = await request();
      if (mounted) {
        setState(() => _blocks = (json as List).cast<Map<String, dynamic>>());
      }
    } catch (e) {
      if (!mounted) return;
      if (_blocks == null) {
        setState(() => _error = e);
      } else {
        toast(context, '$e');
      }
    }
  }

  Future<void> _block() async {
    final name = _nickname.text.trim();
    if (name.isEmpty) return;
    if (!await confirmBlock(context, name, _check?.cost ?? 0)) return;
    final reason = _reason.text.trim();
    await _run(() => widget.session.api.post('/api/v1/messages/blocks',
        {'nickname': name, if (reason.isNotEmpty) 'reason': reason}));
    _nickname.clear();
    _reason.clear();
    await _loadCheck();
  }

  Future<void> _unblock(Map<String, dynamic> block) async {
    if (!await confirm(context, '${block['name']}님의 차단을 풀까요?',
        action: '차단 풀기')) {
      return;
    }
    final api = widget.session.api;
    await _run(() async {
      await api.delete(
          '/api/v1/messages/blocks/${Uri.encodeComponent('${block['key']}')}');
      return api.get('/api/v1/messages/blocks');
    });
  }

  /// 회원 차단하기: 꺼졌으면 안내만, 켜졌으면 규칙, 조건을 채울 때만 입력 칸.
  List<Widget> _blockForm(ThemeData theme) {
    final check = _check;
    if (check == null) return const [];
    Widget note(String text) => Container(
          margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceContainerHighest,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(text, style: theme.textTheme.bodyMedium),
        );
    if (!check.enabled) {
      return [
        note('지금은 회원 차단을 쓰지 않아 새로 차단할 수 없습니다. '
            '이미 차단한 회원은 그대로이고, 위에서 풀 수 있습니다.'),
      ];
    }
    return [
      Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('차단 규칙', style: theme.textTheme.titleSmall),
            const SizedBox(height: 4),
            for (final line in check.rules)
              Padding(
                padding: const EdgeInsets.only(bottom: 2),
                child: Text('· $line', style: theme.textTheme.bodySmall),
              ),
          ],
        ),
      ),
      if (!check.allowed) note('지금은 차단 규칙을 채우지 못해 회원을 차단할 수 없습니다.'),
      if (check.allowed) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _nickname,
            decoration: const InputDecoration(
              label: RequiredLabel('닉네임'),
              helperText: '차단할 회원의 닉네임을 정확히 입력하세요.',
            ),
            textInputAction: TextInputAction.next,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: TextField(
            controller: _reason,
            maxLength: 200,
            decoration: const InputDecoration(
              labelText: '차단 사유',
              helperText: '적지 않아도 됩니다. 관리자만 보고 상대에게는 알리지 않습니다.',
              counterText: '',
            ),
            onSubmitted: (_) => _block(),
          ),
        ),
        const RequiredNote(padding: EdgeInsets.fromLTRB(16, 8, 16, 0)),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: Align(
            alignment: Alignment.centerRight,
            child: FilledButton(onPressed: _block, child: const Text('차단하기')),
          ),
        ),
      ],
    ];
  }

  @override
  Widget build(BuildContext context) {
    final blocks = _blocks;
    return Scaffold(
      appBar: AppBar(title: const Text('차단')),
      body: _error != null
          ? Center(child: OpenFailure(_error!, onRetry: _load))
          : blocks == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.only(bottom: 24),
                  children: [
                    if (blocks.isEmpty)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child:
                            Text('차단한 회원이 없습니다.', textAlign: TextAlign.center),
                      ),
                    for (final block in blocks)
                      ListTile(
                        leading: const Icon(Icons.block),
                        title: Text('${block['name'] ?? ''}'),
                        subtitle: Text('${block['since'] ?? ''}부터'),
                        trailing: TextButton(
                            onPressed: () => _unblock(block),
                            child: const Text('차단 풀기')),
                      ),
                    const Divider(height: 32),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Text('새로 차단',
                          style: Theme.of(context).textTheme.titleMedium),
                    ),
                    const Padding(
                      padding: EdgeInsets.fromLTRB(16, 4, 16, 8),
                      child: Text('차단하면 그 회원과 서로 쪽지를 주고받을 수 없고, 게시판에서 '
                          '그 회원의 글·댓글 내용이 가려지며 이름은 "차단한 회원"으로 보입니다. '
                          '상대에게는 알리지 않습니다.'),
                    ),
                    ..._blockForm(Theme.of(context)),
                  ],
                ),
    );
  }
}
