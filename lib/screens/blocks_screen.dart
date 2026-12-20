import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';

/// 차단한 회원 목록. 차단하면 그 회원의 쪽지를 받지 않고 글·댓글 내용이 가려집니다.
class BlocksScreen extends StatefulWidget {
  const BlocksScreen({super.key, required this.session});

  final Session session;

  @override
  State<BlocksScreen> createState() => _BlocksScreenState();
}

class _BlocksScreenState extends State<BlocksScreen> {
  final _nickname = TextEditingController();
  List<Map<String, dynamic>>? _blocks;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _run(() => widget.session.api.get('/api/v1/messages/blocks'));
  }

  @override
  void dispose() {
    _nickname.dispose();
    super.dispose();
  }

  /// 차단 목록을 주는 요청을 보내고 화면을 바꿉니다.
  Future<void> _run(Future<dynamic> Function() request) async {
    try {
      final json = await request();
      if (mounted) {
        setState(() {
          _blocks = (json as List).cast<Map<String, dynamic>>();
          _error = null;
        });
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
    await _run(() =>
        widget.session.api.post('/api/v1/messages/blocks', {'nickname': name}));
    _nickname.clear();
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

  @override
  Widget build(BuildContext context) {
    final blocks = _blocks;
    return Scaffold(
      appBar: AppBar(title: const Text('차단한 회원')),
      body: _error != null
          ? Center(child: Text('$_error'))
          : blocks == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
                      child: Row(children: [
                        Expanded(
                          child: TextField(
                            controller: _nickname,
                            decoration:
                                const InputDecoration(labelText: '차단할 회원의 닉네임'),
                            onSubmitted: (_) => _block(),
                          ),
                        ),
                        TextButton(onPressed: _block, child: const Text('차단')),
                      ]),
                    ),
                    const Padding(
                      padding: EdgeInsets.symmetric(horizontal: 16),
                      child: Text('차단한 회원의 쪽지는 받지 않고, 글과 댓글의 내용은 가려집니다.'),
                    ),
                    const SizedBox(height: 8),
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
                        subtitle: Text('${block['since'] ?? ''}'),
                        trailing: TextButton(
                            onPressed: () => _unblock(block),
                            child: const Text('차단 풀기')),
                      ),
                  ],
                ),
    );
  }
}
