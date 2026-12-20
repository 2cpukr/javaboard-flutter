import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../config.dart';
import 'article_list_screen.dart';
import 'games_screen.dart';
import 'login_screen.dart';
import 'my_profile_screen.dart';
import 'notifications_screen.dart';

/// 첫 화면: 게시판 목록(그룹별).
class BoardListScreen extends StatefulWidget {
  const BoardListScreen({
    super.key,
    required this.session,
    this.config = const JavaboardConfig(),
  });

  final Session session;
  final JavaboardConfig config;

  @override
  State<BoardListScreen> createState() => _BoardListScreenState();
}

class _BoardListScreenState extends State<BoardListScreen> {
  late Future<List<BoardGroup>> _boards = _load();

  Future<List<BoardGroup>> _load() async {
    final json = await widget.session.api.get('/api/v1/boards') as List;
    return json.map((g) => BoardGroup.from(g as Map<String, dynamic>)).toList();
  }

  void _reload() => setState(() => _boards = _load());

  int _unread = 0;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_loadUnread);
    _loadUnread();
  }

  @override
  void dispose() {
    widget.session.removeListener(_loadUnread);
    super.dispose();
  }

  /// 안 읽은 알림 수(종 아이콘의 숫자). 로그인 상태가 바뀌거나 새로 고칠 때 다시 셉니다.
  Future<void> _loadUnread() async {
    var unread = 0;
    if (widget.session.signedIn) {
      try {
        final json = await widget.session.api
            .get('/api/v1/notifications/unread-count') as Map<String, dynamic>;
        unread = (json['unread'] as num?)?.toInt() ?? 0;
      } catch (_) {}
    }
    if (mounted && unread != _unread) setState(() => _unread = unread);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.config.appName),
        actions: [
          for (final menu in widget.config.menus)
            IconButton(
              tooltip: menu.label,
              icon: Icon(menu.icon),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (context) => menu.builder(context, session))),
            ),
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => session.miniGames
                ? IconButton(
                    tooltip: '미니 게임',
                    icon: const Icon(Icons.sports_esports),
                    onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                            builder: (_) => GamesScreen(session: session))),
                  )
                : const SizedBox.shrink(),
          ),
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => session.signedIn
                ? IconButton(
                    tooltip: _unread > 0 ? '알림 (안 읽음 $_unread)' : '알림',
                    icon: Badge(
                      isLabelVisible: _unread > 0,
                      label: Text(_unread > 99 ? '99+' : '$_unread'),
                      child: const Icon(Icons.notifications_outlined),
                    ),
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) =>
                              NotificationsScreen(session: session)));
                      _loadUnread();
                    },
                  )
                : const SizedBox.shrink(),
          ),
          ListenableBuilder(
            listenable: session,
            builder: (context, _) => session.signedIn
                ? IconButton(
                    tooltip: '내 정보',
                    icon: const Icon(Icons.account_circle),
                    onPressed: () async {
                      await Navigator.of(context).push(MaterialPageRoute(
                          builder: (_) => MyProfileScreen(session: session)));
                      _reload();
                    },
                  )
                : TextButton(
                    onPressed: () async {
                      final ok = await Navigator.of(context).push<bool>(
                          MaterialPageRoute(
                              builder: (_) => LoginScreen(session: session)));
                      if (ok == true) _reload();
                    },
                    child: const Text('로그인'),
                  ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          _reload();
          _loadUnread();
        },
        child: FutureBuilder<List<BoardGroup>>(
          future: _boards,
          builder: (context, snap) {
            if (snap.hasError) {
              return ListView(children: [
                Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('게시판을 불러오지 못했습니다.\n${snap.error}',
                      textAlign: TextAlign.center),
                ),
              ]);
            }
            if (!snap.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            return ListView(
              children: [
                for (final group in snap.data!) ...[
                  if (group.name.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
                      child: Text(group.name,
                          style: Theme.of(context).textTheme.labelLarge),
                    ),
                  for (final board in group.boards)
                    ListTile(
                      title: Text(board.name),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              ArticleListScreen(session: session, board: board),
                        ),
                      ),
                    ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
