import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../home/home_data.dart';
import '../home/shortcuts_row.dart';
import '../widgets/open_failure.dart';
import 'article_list_screen.dart';
import 'board_models.dart';
import 'search_screen.dart';

/// 게시판 탭: 바로가기, 그리고 그룹마다 게시판 이름을 두 칸으로(한눈에 보이게). 누르면 그 게시판의 글 목록.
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
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('게시판'),
          actions: [
            IconButton(
              tooltip: '검색',
              icon: const Icon(Icons.search),
              onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                  builder: (_) => SearchScreen(session: session))),
            ),
            const SizedBox(width: 4),
          ],
        ),
        body: RefreshIndicator(
          onRefresh: onReload,
          child: FutureBuilder<List<BoardGroup>>(
            future: data.boards,
            builder: (context, boards) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 24),
              children: [
                ShortcutsRow(session: session),
                if (boards.hasError &&
                    boards.connectionState == ConnectionState.done)
                  OpenFailure(boards.error!, onRetry: onReload)
                else if (boards.data case final groups?)
                  for (final group in groups)
                    if (group.boards.isNotEmpty)
                      _Group(group,
                          onOpen: (board) => Navigator.of(context).push(
                              MaterialPageRoute(
                                  builder: (_) => ArticleListScreen(
                                      session: session, board: board))))
                    else
                      const SizedBox.shrink()
                else
                  const Padding(
                    padding: EdgeInsets.all(48),
                    child: Center(child: CircularProgressIndicator()),
                  ),
              ],
            ),
          ),
        ),
      );
}

/// 그룹 하나: 옅은 선, 작고 흐린 이름, 두 칸의 게시판 이름.
class _Group extends StatelessWidget {
  const _Group(this.group, {required this.onOpen});

  final BoardGroup group;
  final ValueChanged<BoardItem> onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final boards = group.boards;
    Widget name(BoardItem board) => InkWell(
          onTap: () => onOpen(board),
          child: Container(
            constraints: const BoxConstraints(minHeight: 48),
            padding: const EdgeInsets.symmetric(horizontal: 16),
            alignment: Alignment.centerLeft,
            child: Text(board.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontSize: 16, letterSpacing: 0)),
          ),
        );
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Divider(
          height: 1,
          indent: 16,
          endIndent: 16,
          color: theme.colorScheme.outlineVariant),
      if (group.name.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(group.name,
              style: theme.textTheme.labelMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        ),
      for (var i = 0; i < boards.length; i += 2)
        Row(children: [
          Expanded(child: name(boards[i])),
          Expanded(
              child: i + 1 < boards.length
                  ? name(boards[i + 1])
                  : const SizedBox.shrink()),
        ]),
      const SizedBox(height: 6),
    ]);
  }
}
