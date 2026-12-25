import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/feed_row.dart';
import 'article_list_screen.dart';
import 'home_data.dart';
import 'search_screen.dart';

/// 게시판 탭: 게시판마다 한 줄(이름, 가장 새 글의 시각과 제목). 누르면 그 게시판의 글 목록.
/// 내 게시판(별)은 글 목록 화면 위에서 넣고 뺍니다.
class BoardListScreen extends StatelessWidget {
  const BoardListScreen({
    super.key,
    required this.session,
    required this.data,
    required this.onReload,
  });

  final Session session;
  final HomeData data;

  /// 첫 화면 글과 게시판을 다시 받습니다. 글이 오면 끝납니다.
  final Future<void> Function() onReload;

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
        onRefresh: onReload,
        child: FutureBuilder<List<BoardGroup>>(
          future: data.boards,
          builder: (context, boards) => FutureBuilder<HomePosts?>(
            future: data.home,
            builder: (context, home) {
              if (boards.hasError) {
                return ListView(children: [
                  Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('게시판을 불러오지 못했습니다.\n${boards.error}',
                        textAlign: TextAlign.center),
                  ),
                ]);
              }
              // 이름만 먼저 나왔다가 글 제목이 끼어들지 않게 둘 다 기다립니다(새 글은 못 받아도 이름은 보임).
              if (!boards.hasData ||
                  (!home.hasData &&
                      home.connectionState != ConnectionState.done)) {
                return const Center(child: CircularProgressIndicator());
              }
              return _list(
                  context, boards.data!, home.data?.newest ?? const {});
            },
          ),
        ),
      ),
    );
  }

  Widget _list(BuildContext context, List<BoardGroup> groups,
      Map<String, Map<String, dynamic>> newest) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        for (final group in groups) ...[
          if (group.name.isNotEmpty && group.boards.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
              child: Text(group.name,
                  style: theme.textTheme.labelMedium
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            ),
          for (final board in group.boards)
            _BoardRow(
              board: board,
              post: newest[board.code],
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) =>
                      ArticleListScreen(session: session, board: board))),
            ),
        ],
      ],
    );
  }
}

/// 게시판 한 줄: 이름과 가장 새 글의 시각, 아래에 그 글의 제목. 글이 없어도 줄 높이는 같습니다.
class _BoardRow extends StatelessWidget {
  const _BoardRow(
      {required this.board, required this.post, required this.onTap});

  final BoardItem board;

  /// 가장 새 글(title, date, secret). 없으면 이름만.
  final Map<String, dynamic>? post;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = ArticleTile.metaStyle(context);
    final scaler = MediaQuery.textScalerOf(context);
    final nameLine = scaler.scale(16) * 1.5;
    final postLine = scaler.scale(13) * 1.5;
    final post = this.post;
    return InkWell(
      onTap: onTap,
      child: Container(
        height: 18 + nameLine + postLine + 1,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          border: Border(
              bottom:
                  BorderSide(color: theme.colorScheme.surfaceContainerHigh)),
        ),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          SizedBox(
            height: nameLine,
            child: Row(children: [
              Expanded(
                child: Text(board.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.bodyLarge),
              ),
              if (post != null)
                Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Text('${post['date'] ?? ''}', style: small),
                ),
            ]),
          ),
          if (post != null)
            SizedBox(
              height: postLine,
              child: Row(children: [
                if (post['secret'] == true)
                  Padding(
                    padding: const EdgeInsets.only(right: 4),
                    child: Icon(Icons.lock_outline,
                        size: 13, semanticLabel: '비밀글', color: small?.color),
                  ),
                Expanded(
                  child: Text('${post['title'] ?? ''}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: small?.copyWith(fontSize: 13)),
                ),
              ]),
            ),
        ]),
      ),
    );
  }
}
