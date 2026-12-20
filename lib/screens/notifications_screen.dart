import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/article_body.dart';
import 'article_screen.dart';

/// 알림 목록(새것부터, 스크롤하면 더 불러오기). 누르면 읽음으로 바꾸고 그 글을 엽니다.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.session});

  final Session session;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _items = <AppNotification>[];
  int _page = 0;
  int _totalPages = 1;
  int _unread = 0;
  bool _unreadOnly = false;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _more();
  }

  Future<void> _more() async {
    if (_loading || _page >= _totalPages) return;
    setState(() => _loading = true);
    try {
      final json = await widget.session.api.get(
              '/api/v1/notifications?page=${_page + 1}${_unreadOnly ? '&filter=unread' : ''}')
          as Map<String, dynamic>;
      final nav = (json['nav'] as Map?) ?? const {};
      setState(() {
        _items.addAll(((json['items'] as List?) ?? const [])
            .map((n) => AppNotification.from(n as Map<String, dynamic>)));
        _page = (nav['current'] as num?)?.toInt() ?? _page + 1;
        _totalPages = (nav['total'] as num?)?.toInt() ?? _page;
        _unread = (json['unread'] as num?)?.toInt() ?? 0;
        _error = null;
      });
    } catch (e) {
      setState(() => _error = e);
    } finally {
      setState(() => _loading = false);
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _page = 0;
      _totalPages = 1;
    });
    await _more();
  }

  void _toast(String text) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  Future<void> _open(AppNotification n) async {
    final api = widget.session.api;
    try {
      final to = await api.post('/api/v1/notifications/${n.id}/open')
          as Map<String, dynamic>;
      if (!mounted) return;
      final board = to['boardCode'] as String?;
      final article = (to['articleId'] as num?)?.toInt();
      if (to['kind'] == 'ARTICLE' && board != null && article != null) {
        await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ArticleScreen(
              session: widget.session, boardCode: board, articleId: article),
        ));
      } else if (to['link'] is String) {
        // 앱에 아직 화면이 없는 곳은 웹으로 엽니다.
        await openLink(api, to['link'] as String);
      }
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  Future<void> _delete(AppNotification n) async {
    setState(() => _items.remove(n));
    try {
      await widget.session.api.delete('/api/v1/notifications/${n.id}');
    } catch (e) {
      if (mounted) {
        _toast('$e');
        await _refresh();
      }
    }
  }

  Future<void> _all(String action) async {
    final api = widget.session.api;
    try {
      if (action == 'read') {
        await api.post('/api/v1/notifications/read-all');
      } else {
        final ok = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            content: const Text('알림을 모두 지울까요?'),
            actions: [
              TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('취소')),
              FilledButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('모두 지우기')),
            ],
          ),
        );
        if (ok != true) return;
        await api.delete('/api/v1/notifications');
      }
      if (mounted) await _refresh();
    } catch (e) {
      if (mounted) _toast('$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(
        title: Text(_unread > 0 ? '알림 ($_unread)' : '알림'),
        actions: [
          PopupMenuButton<String>(
            tooltip: '알림 메뉴',
            onSelected: _all,
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'read', child: Text('모두 읽음')),
              PopupMenuItem(value: 'delete', child: Text('모두 지우기')),
            ],
          ),
        ],
      ),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
              width: double.infinity,
              child: SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('전체')),
                  ButtonSegment(value: true, label: Text('안 읽음')),
                ],
                showSelectedIcon: false,
                selected: {_unreadOnly},
                onSelectionChanged: (v) {
                  _unreadOnly = v.first;
                  _refresh();
                },
              )),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) {
                if (n.metrics.extentAfter < 400) _more();
                return false;
              },
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                itemCount: _items.length + 1,
                separatorBuilder: (_, __) => const Divider(height: 1),
                itemBuilder: (context, i) {
                  if (i == _items.length) {
                    final text = _error != null
                        ? '$_error'
                        : _items.isEmpty && !_loading
                            ? (_unreadOnly ? '안 읽은 알림이 없습니다.' : '알림이 없습니다.')
                            : null;
                    if (_loading) {
                      return const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      );
                    }
                    return text == null
                        ? const SizedBox(height: 24)
                        : Padding(
                            padding: const EdgeInsets.all(24),
                            child: Text(text, textAlign: TextAlign.center),
                          );
                  }
                  final n = _items[i];
                  final about = n.post.isNotEmpty ? n.post : n.summary;
                  return ListTile(
                    leading: Icon(
                      n.read
                          ? Icons.notifications_none
                          : Icons.notifications_active,
                      color: n.read
                          ? theme.disabledColor
                          : theme.colorScheme.primary,
                      semanticLabel: n.read ? '읽음' : '안 읽음',
                    ),
                    title: Text(
                      '${n.actor} ${n.sentence}'.trim(),
                      style: TextStyle(
                          fontWeight:
                              n.read ? FontWeight.normal : FontWeight.w600),
                    ),
                    subtitle: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (about.isNotEmpty)
                          Text(about,
                              maxLines: 2, overflow: TextOverflow.ellipsis),
                        Text('${n.label} · ${n.createdAt}', style: small),
                      ],
                    ),
                    trailing: IconButton(
                      tooltip: '알림 지우기',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => _delete(n),
                    ),
                    onTap: () => _open(n),
                  );
                },
              ),
            ),
          ),
        ),
      ]),
    );
  }
}
