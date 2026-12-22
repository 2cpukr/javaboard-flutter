import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../config.dart';
import '../widgets/favorite_boards.dart';
import '../widgets/feed_row.dart';
import '../widgets/paged_list.dart';
import '../widgets/site_banners.dart';
import 'article_list_screen.dart';
import 'attendance_screen.dart';
import 'games_screen.dart';
import 'home_shell.dart';
import 'my_activity_screen.dart';
import 'rankings_screen.dart';
import 'search_screen.dart';

/// 첫 화면(홈 탭): 바로가기 아이콘, 배너, 인기·최근·내 게시판 탭으로 나눈 글 목록.
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.session,
    required this.data,
    required this.favorites,
    required this.onReload,
    required this.onShowBoards,
    this.config = const JavaboardConfig(),
  });

  final Session session;
  final JavaboardConfig config;
  final HomeData data;
  final FavoriteBoards favorites;
  final VoidCallback onReload;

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
      body: FutureBuilder<Map<String, dynamic>?>(
        future: data.home,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const _Waiting();
          }
          final home = snap.data;
          List<Map<String, dynamic>> rows(String key) =>
              ((home?[key] as List?) ?? const []).cast<Map<String, dynamic>>();
          final popular = rows('popular');
          final tabs = <(String, Widget)>[
            if (popular.isNotEmpty) ('인기', _Feed(session, popular, onReload)),
            (
              '최근',
              _Feed(session, rows('recent'), onReload, failed: home == null)
            ),
            ('내 게시판', _FavoriteFeed(session, favorites, onShowBoards)),
          ];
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
                            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4)),
                      ]),
                ),
                SliverPersistentHeader(
                  pinned: true,
                  delegate: _TabsHeader(
                    TabBar(
                      isScrollable: true,
                      tabAlignment: TabAlignment.start,
                      tabs: [for (final tab in tabs) Tab(text: tab.$1)],
                    ),
                    theme.scaffoldBackgroundColor,
                  ),
                ),
              ],
              body: TabBarView(children: [for (final tab in tabs) tab.$2]),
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
              if (favorites.boards.isNotEmpty) ('내 게시판', favorites.boards),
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
    _push(
        context,
        (_) => ArticleListScreen(
            session: session, board: board, write: true, favorites: favorites));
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
          if (session.signedIn) ...[
            (
              Icons.leaderboard_outlined,
              '회원 순위',
              (_) => RankingsScreen(session: session)
            ),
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
            const SizedBox(height: 24),
          ],
        ],
      ),
    );
  }
}

/// 인기·최근 탭: 첫 화면 글(GET /api/v1/home) 목록. 당겨서 새로 고침.
class _Feed extends StatelessWidget {
  const _Feed(this.session, this.rows, this.onReload, {this.failed = false});

  final Session session;
  final List<Map<String, dynamic>> rows;
  final VoidCallback onReload;

  /// 글이 없는 것이 아니라 서버에서 불러오지 못했는지.
  final bool failed;

  @override
  Widget build(BuildContext context) => RefreshIndicator(
        onRefresh: () async => onReload(),
        child: failed
            ? ListView(padding: const EdgeInsets.all(32), children: [
                const Text('서버에 연결하지 못했습니다.\n인터넷 연결을 확인하고 다시 시도해 주세요.',
                    textAlign: TextAlign.center),
                const SizedBox(height: 8),
                Center(
                    child: TextButton(
                        onPressed: onReload, child: const Text('다시 시도'))),
              ])
            : rows.isEmpty
                ? ListView(children: const [
                    Padding(
                      padding: EdgeInsets.all(32),
                      child: Text('아직 글이 없습니다.', textAlign: TextAlign.center),
                    ),
                  ])
                : ListView(
                    padding: const EdgeInsets.only(bottom: 88),
                    children: [
                      for (final row in rows) FeedRow.fromHome(session, row),
                    ],
                  ),
      );
}

/// 내 게시판 탭: 별을 누른 게시판들의 첫 쪽을 모아 새 글부터(글 번호는 사이트 전체에서 늘어남).
class _FavoriteFeed extends StatefulWidget {
  const _FavoriteFeed(this.session, this.favorites, this.onShowBoards);

  final Session session;
  final FavoriteBoards favorites;
  final VoidCallback onShowBoards;

  @override
  State<_FavoriteFeed> createState() => _FavoriteFeedState();
}

class _FavoriteFeedState extends State<_FavoriteFeed>
    with AutomaticKeepAliveClientMixin {
  /// 한 번에 보이는 글 수.
  static const _shown = 30;

  late Future<List<(BoardItem, ArticleRow)>> _rows = _load();
  String _loadedFor = '';

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    widget.favorites.addListener(_changed);
  }

  @override
  void dispose() {
    widget.favorites.removeListener(_changed);
    super.dispose();
  }

  String get _codes => widget.favorites.boards.map((b) => b.code).join(',');

  void _changed() {
    if (_codes == _loadedFor) return;
    setState(() {
      _rows = _load();
    });
  }

  Future<List<(BoardItem, ArticleRow)>> _load() async {
    _loadedFor = _codes;
    final pages = await Future.wait([
      for (final board in widget.favorites.boards)
        widget.session.api
            .get('/api/v1/boards/${board.code}/articles')
            .then((json) => [
                  for (final r in ((json as Map)['rows'] as List?) ?? const [])
                    (board, ArticleRow.from(r as Map<String, dynamic>))
                ])
            .catchError((_) => <(BoardItem, ArticleRow)>[]),
    ]);
    final all = pages.expand((rows) => rows).toList()
      ..sort((a, b) => b.$2.id.compareTo(a.$2.id));
    return all.take(_shown).toList();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.favorites.boards.isEmpty) {
      return ListView(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(32, 40, 32, 12),
          child: Text('게시판 탭에서 ☆을 누른 게시판의 새 글을 여기에 모아 보여 드려요.',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodyMedium),
        ),
        Center(
          child: OutlinedButton(
              onPressed: widget.onShowBoards, child: const Text('게시판 보기')),
        ),
      ]);
    }
    return RefreshIndicator(
      onRefresh: () async {
        setState(() {
          _rows = _load();
        });
        await _rows;
      },
      child: FutureBuilder<List<(BoardItem, ArticleRow)>>(
        future: _rows,
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          return ListView(
            padding: const EdgeInsets.only(bottom: 88),
            children: [
              for (final (board, row) in snap.data!)
                FeedRow(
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
                ),
            ],
          );
        },
      ),
    );
  }
}
