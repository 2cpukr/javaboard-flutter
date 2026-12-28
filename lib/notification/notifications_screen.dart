import 'dart:async';

import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/feed_row.dart';
import '../widgets/confirm.dart';
import '../widgets/count_tab.dart';
import '../widgets/faint_color.dart';
import '../widgets/paged_list.dart';
import '../widgets/toast.dart';
import 'app_notification.dart';
import 'destination.dart';

/// 알림 목록(새것부터, 스크롤하면 더 불러오기). 누르면 읽음으로 바꾸고 그 댓글이나 화면을 엽니다.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen(
      {super.key, required this.session, this.visits, this.onUnread});

  final Session session;

  /// 이 탭을 다시 열거나 앱으로 돌아오면 울립니다. 그때 새 알림을 받습니다.
  final Listenable? visits;

  /// 목록을 받을 때마다 안 읽은 수를 알립니다.
  final ValueChanged<int>? onUnread;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _tabs = [
    ('', '전체', '알림이 없습니다.'),
    ('&filter=unread', '안 읽음', '안 읽은 알림이 없습니다.'),
  ];
  final _lists = [
    for (final _ in _tabs) GlobalKey<PagedListState<AppNotification>>()
  ];
  int _unread = 0;

  /// 지운 알림의 번호. 지우는 동안 다시 받은 목록에 섞여 와도 다시 보이지 않게 합니다.
  final _deleted = <int>{};

  /// 여는 중인 알림의 번호(가장 나중에 누른 것).
  int? _opening;

  /// 하나를 지우면 아래 알림이 그 자리로 올라옵니다. 빠르게 두 번 눌러 그 알림까지 지우거나 열지 않게
  /// 잠깐은 누른 것을 넘깁니다.
  Timer? _moved;
  bool get _justMoved => _moved?.isActive ?? false;

  @override
  void initState() {
    super.initState();
    widget.visits?.addListener(_renew);
  }

  @override
  void dispose() {
    widget.visits?.removeListener(_renew);
    _moved?.cancel();
    super.dispose();
  }

  Future<PageData<AppNotification>> _load(String filter, int page) async {
    final json = await widget.session.api
        .get('/api/v1/notifications?page=$page$filter') as Map<String, dynamic>;
    final unread = (json['unread'] as num?)?.toInt() ?? 0;
    if (mounted) {
      setState(() => _unread = unread);
      widget.onUnread?.call(unread);
    }
    final nav = (json['nav'] as Map?) ?? const {};
    final current = (nav['current'] as num?)?.toInt() ?? page;
    return (
      items: ((json['items'] as List?) ?? const [])
          .map((n) => AppNotification.from(n as Map<String, dynamic>))
          .where((n) => !_deleted.contains(n.id))
          .toList(),
      page: current,
      totalPages: (nav['total'] as num?)?.toInt() ?? current,
    );
  }

  /// 보던 자리 그대로 다시 받습니다.
  void _renew() {
    for (final list in _lists) {
      list.currentState?.renew();
    }
  }

  Future<void> _open(AppNotification n) async {
    if (_justMoved || _opening == n.id) return;
    _opening = n.id;
    try {
      final to = await widget.session.api
          .post('/api/v1/notifications/${n.id}/open') as Map<String, dynamic>;
      // 기다리는 사이 다른 알림을 눌렀으면 그것만 엽니다.
      if (!mounted || _opening != n.id) return;
      await openDestination(context, widget.session, to);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (_opening == n.id) _opening = null;
    }
    if (mounted) _renew();
  }

  Future<void> _delete(AppNotification n) async {
    if (_justMoved) return;
    _moved = Timer(const Duration(milliseconds: 500), () {});
    _deleted.add(n.id);
    for (final list in _lists) {
      list.currentState?.remove(n);
    }
    try {
      await widget.session.api.delete('/api/v1/notifications/${n.id}');
    } catch (e) {
      _deleted.remove(n.id);
      if (mounted) toast(context, '$e');
    }
    if (mounted) _renew();
  }

  Future<void> _all(String action) async {
    final api = widget.session.api;
    try {
      if (action == 'read') {
        await api.post('/api/v1/notifications/read-all');
      } else {
        if (!await confirm(context, '알림을 모두 삭제할까요?', action: '전체 삭제')) return;
        await api.delete('/api/v1/notifications');
      }
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
    if (mounted) _renew();
  }

  @override
  Widget build(BuildContext context) => DefaultTabController(
        length: _tabs.length,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('알림'),
            actions: [
              PopupMenuButton<String>(
                tooltip: '알림 메뉴',
                onSelected: _all,
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'read', child: Text('모두 읽음')),
                  PopupMenuItem(value: 'delete', child: Text('전체 삭제')),
                ],
              ),
            ],
            bottom: TabBar(tabs: [
              for (final (filter, label, _) in _tabs)
                CountTab(label, count: filter.isEmpty ? 0 : _unread),
            ]),
          ),
          body: TabBarView(children: [
            for (final (i, (filter, _, empty)) in _tabs.indexed)
              PagedList<AppNotification>(
                key: _lists[i],
                emptyText: empty,
                load: (page) => _load(filter, page),
                itemBuilder: (_, n) => NotificationTile(n,
                    onTap: () => _open(n), onDelete: () => _delete(n)),
              ),
          ]),
        ),
      );
}

/// 알림 한 줄(글 목록과 같은 두 줄): 위 줄은 남긴 말이나 있었던 일, 아래 줄은 누가·무엇·언제·어느 글.
class NotificationTile extends StatelessWidget {
  const NotificationTile(this.notification,
      {super.key, required this.onTap, required this.onDelete});

  final AppNotification notification;
  final VoidCallback onTap;
  final VoidCallback onDelete;

  /// 남긴 말이나 제목(summary)만으로 무슨 일인지 아는 종류. 그 밖에는 있었던 일을 문장으로 씁니다.
  static const _said = {
    'COMMENT',
    'COMMENT_REPLY',
    'ARTICLE_REPLY',
    'MESSAGE',
    'SITE_MESSAGE',
    'MARKETING',
    'MARKETING_CONSENT',
    'NOTICE',
  };

  @override
  Widget build(BuildContext context) {
    final n = notification;
    final said = _said.contains(n.type) && n.summary.isNotEmpty;
    // 글 제목은 아래 줄에 나오므로, 글이 없는 알림만 내용(받은 포인트 등)을 덧붙입니다.
    final text = said
        ? n.summary
        : '${n.actor}${n.sentence}${n.post.isEmpty ? ' ${n.summary}' : ''}'
            .trim();
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.only(left: 16, top: 9, bottom: 9),
        child: Row(children: [
          Expanded(
            child: TwoLines(
              text,
              semanticsLabel: n.read ? null : '안 읽음, $text',
              strong: !n.read,
              // 사이트가 알리는 문장은 자르지 않습니다(AI 앱 연결 안내 등).
              lines: said ? 1 : null,
              meta: [
                if (said) n.actor,
                n.label,
                n.createdAt,
                if (n.post.isNotEmpty) n.post,
              ],
            ),
          ),
          IconButton(
            tooltip: '삭제',
            icon: Icon(Icons.delete_outline,
                size: 20, color: faintColor(context)),
            onPressed: onDelete,
          ),
        ]),
      ),
    );
  }
}
