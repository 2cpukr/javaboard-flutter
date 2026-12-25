import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/favorite_boards.dart';
import '../widgets/read_mark.dart';
import 'article_list_screen.dart';
import 'article_screen.dart';
import 'home_shell.dart';
import 'search_screen.dart';

/// 게시판 탭: 관리자가 앱 설정에서 고른 게시판은 최근 글 상자로, 나머지는 이름만.
/// 내 게시판(별)은 게시판 목록 화면 위에서 넣고 뺍니다.
class BoardListScreen extends StatelessWidget {
  const BoardListScreen({
    super.key,
    required this.session,
    required this.data,
    required this.favorites,
    required this.onReload,
  });

  final Session session;
  final HomeData data;
  final FavoriteBoards favorites;
  final VoidCallback onReload;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('게시판'),
        actions: [
          IconButton(
            tooltip: '검색',
            icon: const Icon(Icons.search),
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => SearchScreen(session: session))),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async => onReload(),
        child: FutureBuilder<List<BoardGroup>>(
          future: data.boards,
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
            return FutureBuilder<Map<String, dynamic>?>(
              future: data.home,
              builder: (context, home) => ListenableBuilder(
                listenable: favorites,
                builder: (context, _) =>
                    _list(context, snap.data!, _recent(home.data)),
              ),
            );
          },
        ),
      ),
    );
  }

  /// 게시판 코드 → 상자에 보일 글(GET /api/v1/home의 groups).
  static Map<String, List<Map<String, dynamic>>> _recent(
      Map<String, dynamic>? home) {
    final recent = <String, List<Map<String, dynamic>>>{};
    for (final group in (home?['groups'] as List?) ?? const []) {
      for (final board in (group as Map)['boards'] as List? ?? const []) {
        recent['${board['code']}'] =
            ((board['articles'] as List?) ?? const []).cast();
      }
    }
    return recent;
  }

  Widget _list(BuildContext context, List<BoardGroup> groups,
      Map<String, List<Map<String, dynamic>>> recent) {
    final theme = Theme.of(context);
    final label = theme.textTheme.labelMedium
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final boxed = [
      for (final group in groups)
        for (final board in group.boards)
          if (recent.containsKey(board.code)) board
    ];
    final rest = [
      for (final group in groups)
        (
          group.name,
          [
            for (final board in group.boards)
              if (!recent.containsKey(board.code)) board
          ]
        )
    ].where((g) => g.$2.isNotEmpty).toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 24),
      children: [
        for (final board in boxed)
          _BoardBox(
              session: session,
              board: board,
              rows: recent[board.code]!,
              favorites: favorites),
        for (final (name, boards) in rest) ...[
          if (name.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
              child: Text(name, style: label),
            ),
          for (final board in boards)
            ListTile(
              contentPadding: const EdgeInsets.only(left: 8),
              title: Text(board.name),
              onTap: () => _open(context, board),
            ),
        ],
      ],
    );
  }

  void _open(BuildContext context, BoardItem board) =>
      Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ArticleListScreen(
              session: session, board: board, favorites: favorites)));
}

/// 게시판 하나의 상자: 작은 회색 이름, 최근 글 몇 줄(제목·댓글 수·날짜).
class _BoardBox extends StatelessWidget {
  const _BoardBox({
    required this.session,
    required this.board,
    required this.rows,
    required this.favorites,
  });

  final Session session;
  final BoardItem board;
  final List<Map<String, dynamic>> rows;
  final FavoriteBoards favorites;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final small = theme.textTheme.bodySmall;
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      color: colors.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
        borderRadius: BorderRadius.circular(12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          onTap: () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) => ArticleListScreen(
                  session: session, board: board, favorites: favorites))),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 10, 4, 2),
            child: Row(children: [
              Expanded(
                child: Text(board.name,
                    style: theme.textTheme.labelLarge
                        ?.copyWith(color: colors.onSurfaceVariant)),
              ),
              Icon(Icons.chevron_right,
                  size: 20, color: colors.onSurfaceVariant),
              const SizedBox(width: 8),
            ]),
          ),
        ),
        if (rows.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
            child: Text('아직 글이 없습니다.', style: small),
          ),
        for (final row in rows)
          ReadBuilder(
              reads: session.reads,
              post: (row['id'] as num).toInt(),
              builder: (context, read) => InkWell(
                    onTap: () => Navigator.of(context).push(MaterialPageRoute(
                        builder: (_) => ArticleScreen(
                            session: session,
                            boardCode: board.code,
                            articleId: (row['id'] as num).toInt()))),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 7, 14, 7),
                      child: Row(children: [
                        if (row['secret'] == true)
                          Padding(
                            padding: const EdgeInsets.only(right: 4),
                            child: Icon(Icons.lock_outline,
                                size: 14,
                                semanticLabel: '비밀글',
                                color: small?.color),
                          ),
                        Expanded(
                          child: Text('${row['title']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: postTitleStyle(
                                  context,
                                  theme.textTheme.bodyLarge
                                      ?.copyWith(fontSize: 15),
                                  read: read != null)),
                        ),
                        CommentCount((row['comments'] as num?)?.toInt() ?? 0,
                            read: read, style: small),
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: Text('${row['date'] ?? ''}',
                              style: small?.copyWith(color: colors.outline)),
                        ),
                      ]),
                    ),
                  )),
        const SizedBox(height: 6),
      ]),
    );
  }
}
