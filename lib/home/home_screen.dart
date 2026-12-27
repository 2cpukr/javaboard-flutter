import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../attendance/attendance_screen.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../board/article_list_screen.dart';
import '../board/article_models.dart';
import '../board/board_models.dart';
import '../board/feed_row.dart';
import '../board/search_screen.dart';
import '../config.dart';
import '../member/my_activity_screen.dart';
import '../minigame/games_screen.dart';
import '../point/rankings_screen.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'home_data.dart';
import 'site_banners.dart';

/// 첫 화면(홈 탭): 바로가기 아이콘, 배너, 인기·최근·내 게시판 탭으로 나눈 글 목록.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.session,
    required this.data,
    required this.onReload,
    required this.onShowBoards,
    this.config = const JavaboardConfig(),
  });

  final Session session;
  final JavaboardConfig config;
  final HomeData data;

  /// 첫 화면 글과 게시판을 다시 받습니다. 글이 오면 끝납니다.
  final Future<void> Function() onReload;

  /// 내 게시판이 비었을 때 게시판 탭으로 가는 버튼.
  final VoidCallback onShowBoards;

  void _push(BuildContext context, WidgetBuilder builder) =>
      Navigator.of(context).push(MaterialPageRoute(builder: builder));

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(config.appName,
            style: theme.textTheme.titleLarge?.copyWith(
                color: theme.colorScheme.primary, fontWeight: FontWeight.w700)),
        actions: [
          for (final menu in config.menus)
            IconButton(
              tooltip: menu.label,
              icon: Icon(menu.icon),
              onPressed: () =>
                  _push(context, (context) => menu.builder(context, session)),
            ),
          IconButton(
            tooltip: '검색',
            icon: const Icon(Icons.search),
            onPressed: () =>
                _push(context, (_) => SearchScreen(session: session)),
          ),
        ],
      ),
      floatingActionButton: ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? FloatingActionButton(
                tooltip: '글쓰기',
                onPressed: () => _write(context),
                child: const Icon(Icons.edit),
              )
            : const SizedBox.shrink(),
      ),
      body: FutureBuilder<HomePosts?>(
        future: data.home,
        builder: (context, snap) {
          final home = snap.data;
          // 다시 받는 동안에는 보던 글을 그대로 둡니다.
          if (home == null && snap.connectionState != ConnectionState.done) {
            return const _Waiting();
          }
          final popular = home?.popular ?? const [];
          final tabs = <(String, Widget)>[
            if (popular.isNotEmpty) ('인기', _Feed(session, popular, onReload)),
            (
              '최근',
              home == null
                  ? _Failed(onReload)
                  : _RecentFeed(session, home.recent, onReload)
            ),
            ('내 게시판', _FavoriteFeed(session, data.favorites, onShowBoards)),
          ];
          final tabBar = TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: [for (final tab in tabs) Tab(text: tab.$1)],
          );
          return DefaultTabController(
            key: ValueKey(tabs.length),
            length: tabs.length,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Shortcuts(session: session),
                        SiteBanners(
                            session: session,
                            slot: 'HOME_TOP',
                            banners: data.banners,
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4)),
                      ]),
                ),
                // 목록이 탭 줄 뒤로 들어가지 않게 탭 줄만큼 비우고 시작합니다.
                // (한 탭을 내린 채 다른 탭을 열면 첫 글이 가려졌습니다.)
                SliverOverlapAbsorber(
                  handle:
                      NestedScrollView.sliverOverlapAbsorberHandleFor(context),
                  sliver: SliverPersistentHeader(
                    pinned: true,
                    delegate:
                        _TabsHeader(tabBar, theme.scaffoldBackgroundColor),
                  ),
                ),
              ],
              body: Padding(
                padding: EdgeInsets.only(top: tabBar.preferredSize.height),
                child: TabBarView(children: [for (final tab in tabs) tab.$2]),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 글쓰기: 게시판을 고르면 그 게시판의 글쓰기 화면을 엽니다(내 게시판이 위에).
  Future<void> _write(BuildContext context) async {
    final List<BoardGroup> groups;
    try {
      groups = await data.boards;
    } catch (e) {
      if (context.mounted) toast(context, '$e');
      return;
    }
    if (!context.mounted) return;
    final favorites = session.favorites.boards;
    final board = await showModalBottomSheet<BoardItem>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.6,
        builder: (context, controller) => ListView(
          controller: controller,
          children: [
            for (final (name, boards) in [
              if (favorites.isNotEmpty) ('내 게시판', favorites),
              for (final group in groups) (group.name, group.boards),
            ]) ...[
              if (name.isNotEmpty) _GroupLabel(name),
              for (final b in boards)
                ListTile(
                  title: Text(b.name),
                  onTap: () => Navigator.of(context).pop(b),
                ),
            ],
          ],
        ),
      ),
    );
    if (board == null || !context.mounted) return;
    _push(context,
        (_) => ArticleListScreen(session: session, board: board, write: true));
  }
}

/// 작고 조용한 묶음 이름(굵은 제목 대신).
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
      child: Text(text,
          style: theme.textTheme.labelMedium
              ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
    );
  }
}

/// 바로가기: 아이콘만, 길게 누르면 이름. 켜진 기능만 보입니다.
class _Shortcuts extends StatelessWidget {
  const _Shortcuts({required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: session,
      builder: (context, _) {
        final items = <(IconData, String, WidgetBuilder)>[
          if (session.attendance)
            (
              Icons.event_available,
              '출석체크',
              (_) => AttendanceScreen(session: session)
            ),
          if (session.miniGames)
            (
              Icons.sports_esports_outlined,
              '미니 게임',
              (_) => GamesScreen(session: session)
            ),
          (
            Icons.leaderboard_outlined,
            '회원순위',
            (_) => session.remembered
                ? RankingsScreen(session: session)
                : LoginScreen(session: session)
          ),
          if (session.remembered) ...[
            (
              Icons.bookmark_border,
              '스크랩',
              (_) => MyActivityScreen(session: session, initial: 2)
            ),
          ],
        ];
        if (items.isEmpty) return const SizedBox(height: 4);
        final colors = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
          child: Row(children: [
            for (final (icon, label, open) in items)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: IconButton.filledTonal(
                  tooltip: label,
                  iconSize: 24,
                  style: IconButton.styleFrom(
                    fixedSize: const Size(46, 46),
                    backgroundColor: colors.secondaryContainer,
                    foregroundColor: colors.primary,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14)),
                  ),
                  icon: Icon(icon),
                  onPressed: () => Navigator.of(context)
                      .push(MaterialPageRoute(builder: open)),
                ),
              ),
          ]),
        );
      },
    );
  }
}

class _TabsHeader extends SliverPersistentHeaderDelegate {
  _TabsHeader(this.tabs, this.background);

  final TabBar tabs;
  final Color background;

  @override
  double get minExtent => tabs.preferredSize.height;

  @override
  double get maxExtent => tabs.preferredSize.height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) =>
      ColoredBox(color: background, child: tabs);

  @override
  bool shouldRebuild(_TabsHeader old) =>
      old.tabs != tabs || old.background != background;
}

/// 글이 오기 전: 바로가기·탭·글 두 줄이 들어올 자리에 회색 줄.
class _Waiting extends StatelessWidget {
  const _Waiting();

  /// 제목 줄의 너비(화면 너비에 대한 비율). 길이가 다른 제목처럼 보이게.
  static const _titles = [0.72, 0.58, 0.8, 0.5];

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.surfaceContainerHighest;
    Widget block(double? width, double height, [double radius = 6]) =>
        Container(
          width: width,
          height: height,
          decoration: BoxDecoration(
              color: color, borderRadius: BorderRadius.circular(radius)),
        );
    return Semantics(
      label: '불러오는 중',
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 5, 16, 0),
        children: [
          Row(children: [
            for (var i = 0; i < 4; i++) ...[
              block(46, 46, 14),
              const SizedBox(width: 8),
            ],
          ]),
          const SizedBox(height: 24),
          Row(children: [
            block(40, 16),
            const SizedBox(width: 24),
            block(70, 16),
          ]),
          const SizedBox(height: 28),
          for (var i = 0; i < 12; i++) ...[
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: _titles[i % _titles.length],
              child: block(null, 16),
            ),
            const SizedBox(height: 10),
            Align(alignment: Alignment.centerLeft, child: block(140, 11)),
            const SizedBox(height: 44),
          ],
        ],
      ),
    );
  }
}

/// 인기·최근 탭의 글 목록. 당겨서 새로 고침.
class _Feed extends StatelessWidget {
  const _Feed(this.session, this.rows, this.onReload,
      {this.tail = const SizedBox(height: _gap), this.skip = 0});

  /// 앞에서 아직 보이지 않을 글의 수.
  final int skip;

  /// 마지막 글이 글쓰기 버튼에 가리지 않을 빈 자리.
  static const _gap = 88.0;

  final Session session;
  final List<Map<String, dynamic>> rows;
  final Future<void> Function() onReload;

  /// 목록 끝에 두는 것.
  final Widget tail;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onReload,
        child: rows.isEmpty
            ? ListView(children: const [
                Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('아직 글이 없습니다.', textAlign: TextAlign.center),
                ),
              ])
            : ListView.builder(
                // 탭을 옮겼다 돌아와도 보던 자리에. 새로 받으면 맨 위부터.
                key: PageStorageKey(identityHashCode(rows)),
                padding: EdgeInsets.zero,
                itemCount: rows.length - skip + 1,
                itemBuilder: (context, i) => i < rows.length - skip
                    ? FeedRow.fromHome(session, rows[skip + i])
                    : tail),
      );
}

/// 최근 탭: 첫 화면에 온 글 뒤로, 끝이 가까워지면 다음 글을 이어 받습니다.
class _RecentFeed extends StatefulWidget {
  const _RecentFeed(this.session, this.posts, this.onReload);

  final Session session;
  final RecentPosts posts;
  final Future<void> Function() onReload;

  @override
  State<_RecentFeed> createState() => _RecentFeedState();
}

class _RecentFeedState extends State<_RecentFeed> {
  @override
  void initState() {
    super.initState();
    widget.posts.addListener(_changed);
  }

  @override
  void didUpdateWidget(_RecentFeed old) {
    super.didUpdateWidget(old);
    old.posts.removeListener(_changed);
    widget.posts.addListener(_changed);
  }

  @override
  void dispose() {
    widget.posts.removeListener(_changed);
    super.dispose();
  }

  /// 높이를 재는 중이라 아직 목록에 넣지 않은 새 글의 수.
  int _incoming = 0;
  final _incomingRows = GlobalKey();

  /// 위에 새 글이 들어오면 그 높이를 잰 뒤 그만큼 내려 보던 글이 그 자리에 있게 합니다(줄마다 높이가 다름).
  /// 맨 위를 보던 중이면 새 글이 보입니다.
  void _changed() {
    final added = widget.posts.added;
    final reading =
        PrimaryScrollController.of(context).positions.any((p) => p.pixels > 0);
    setState(() {
      if (added > 0 && reading) _incoming += added;
    });
    if (_incoming > 0) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _addIncoming());
    }
  }

  void _addIncoming() {
    if (!mounted || _incoming == 0) return;
    final by = _incomingRows.currentContext?.size?.height ?? 0;
    setState(() => _incoming = 0);
    for (final list in PrimaryScrollController.of(context).positions) {
      if (list.pixels > 0) list.jumpTo(list.pixels + by);
    }
  }

  bool _nearEnd(Notification n) {
    final near = switch (n) {
      ScrollNotification(:final metrics) => metrics.extentAfter < 400,
      // 화면이 커서 내릴 것이 없으면(태블릿) 누르지 않아도 이어 받습니다.
      ScrollMetricsNotification(:final metrics) => metrics.extentAfter == 0,
      _ => false,
    };
    if (near) widget.posts.more();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final posts = widget.posts;
    return NotificationListener<Notification>(
      onNotification: _nearEnd,
      child: Stack(children: [
        if (_incoming > 0)
          Offstage(
            child: SingleChildScrollView(
              primary: false,
              child: Column(key: _incomingRows, children: [
                for (final row in posts.rows.take(_incoming))
                  FeedRow.fromHome(widget.session, row),
              ]),
            ),
          ),
        _Feed(widget.session, posts.rows, widget.onReload,
            skip: _incoming,
            tail: posts.failed
                ? OpenFailure('글을 더 불러오지 못했습니다.', onRetry: posts.retry)
                : SizedBox(
                    height: _Feed._gap,
                    child: posts.loading
                        ? const Center(child: CircularProgressIndicator())
                        : null)),
      ]),
    );
  }
}

/// 글이 없는 것이 아니라 서버에서 불러오지 못한 때.
class _Failed extends StatelessWidget {
  const _Failed(this.onReload);

  final Future<void> Function() onReload;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: onReload,
        child: ListView(children: [
          OpenFailure(ApiException.unreachable(), onRetry: onReload),
        ]),
      );
}

/// 내 게시판 탭: 별을 누른 게시판들의 새 글.
class _FavoriteFeed extends StatefulWidget {
  const _FavoriteFeed(this.session, this.posts, this.onShowBoards);

  final Session session;
  final FavoritePosts posts;
  final VoidCallback onShowBoards;

  @override
  State<_FavoriteFeed> createState() => _FavoriteFeedState();
}

class _FavoriteFeedState extends State<_FavoriteFeed> {
  Future<void> _reload() {
    widget.posts.forget();
    setState(() {});
    return widget.posts.rows;
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: widget.session.favorites,
      builder: (context, _) => widget.session.favorites.boards.isEmpty
          ? _noBoards(context)
          : RefreshIndicator(
              onRefresh: _reload,
              child: FutureBuilder<List<(BoardItem, ArticleRow)>>(
                future: widget.posts.rows,
                builder: (context, snap) => !snap.hasData
                    ? const Center(child: CircularProgressIndicator())
                    : _list(snap.data!),
              ),
            ));

  Widget _noBoards(BuildContext context) => ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 40, 32, 12),
          child: WordText(
              '자주 보는 게시판을 열고 오른쪽 위 ☆을 누르면 그 게시판의 새 글을 여기에 모아 보여 드려요.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
        ),
        Center(
          child: OutlinedButton(
              onPressed: widget.onShowBoards, child: const Text('게시판 보기')),
        ),
      ]);

  Widget _list(List<(BoardItem, ArticleRow)> rows) => ListView.builder(
        key: const PageStorageKey('내 게시판'),
        padding: const EdgeInsets.only(bottom: _Feed._gap),
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final (board, row) = rows[i];
          return FeedRow(
            session: widget.session,
            boardCode: board.code,
            boardName: board.name,
            article: {
              'id': row.id,
              'title': row.title,
              'author': row.author.name,
              'date': row.date,
              'comments': row.comments,
              'secret': row.secret,
            },
          );
        },
      );
}
