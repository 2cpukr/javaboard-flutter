import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';
import 'blocks_screen.dart';
import 'message_screen.dart';
import 'message_write_screen.dart';

/// 쪽지함: 받은 쪽지, 보낸 쪽지, 보관함.
class MessagesScreen extends StatefulWidget {
  const MessagesScreen({super.key, required this.session});

  final Session session;

  @override
  State<MessagesScreen> createState() => _MessagesScreenState();
}

class _MessagesScreenState extends State<MessagesScreen> {
  static const _boxes = [
    ('inbox', '받은 쪽지'),
    ('sent', '보낸 쪽지'),
    ('kept', '보관함')
  ];
  final _keys = [
    for (final _ in _boxes) GlobalKey<PagedListState<Map<String, dynamic>>>()
  ];

  void _refreshAll() {
    for (final key in _keys) {
      key.currentState?.refresh();
    }
  }

  Future<void> _write() async {
    final sent = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => MessageWriteScreen(session: widget.session)));
    if (sent == true) _refreshAll();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final api = widget.session.api;
    return DefaultTabController(
      length: _boxes.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('쪽지'),
          actions: [
            IconButton(
              tooltip: '차단한 회원',
              icon: const Icon(Icons.block),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => BlocksScreen(session: widget.session))),
            ),
          ],
          bottom: TabBar(tabs: [for (final box in _boxes) Tab(text: box.$2)]),
        ),
        floatingActionButton: FloatingActionButton(
          tooltip: '쪽지 쓰기',
          onPressed: _write,
          child: const Icon(Icons.edit),
        ),
        body: TabBarView(children: [
          for (final (i, box) in _boxes.indexed)
            PagedList<Map<String, dynamic>>(
              key: _keys[i],
              emptyText: '쪽지가 없습니다.',
              load: (page) async => pageOf(
                  await api.get('/api/v1/messages?box=${box.$1}&page=$page')),
              itemBuilder: (context, row) {
                final received = row['received'] == true;
                final unread = received && row['readAt'] == null;
                return ListTile(
                  leading: Icon(
                    received ? Icons.mail_outline : Icons.send_outlined,
                    color: unread ? theme.colorScheme.primary : theme.hintColor,
                    semanticLabel:
                        received ? (unread ? '받은 쪽지, 안 읽음' : '받은 쪽지') : '보낸 쪽지',
                  ),
                  title: Text(
                    (row['title'] as String?) ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontWeight:
                            unread ? FontWeight.w600 : FontWeight.normal),
                  ),
                  subtitle: Text(
                    '${row['counterpart'] ?? ''} · ${row['sentAt'] ?? ''}'
                    '${!received && row['readAt'] == null ? ' · 안 읽음' : ''}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  trailing: row['kept'] == true
                      ? Icon(Icons.bookmark,
                          size: 18,
                          color: theme.hintColor,
                          semanticLabel: '보관함')
                      : null,
                  onTap: () async {
                    await Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => MessageScreen(
                          session: widget.session,
                          id: (row['id'] as num).toInt()),
                    ));
                    _refreshAll();
                  },
                );
              },
            ),
        ]),
      ),
    );
  }
}
