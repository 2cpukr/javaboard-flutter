import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../home/shortcut_screens.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'article_list_screen.dart';
import 'board_models.dart';
import 'favorite_boards.dart';

/// 마이페이지의 "내 게시판": 끌어서 순서를 바꾸고 ×로 빼며, 그 아래에서 메뉴의 모든 것을 켜고 끕니다.
/// 게시판의 별과 같은 목록입니다.
class MyBoardsScreen extends StatefulWidget {
  const MyBoardsScreen({super.key, required this.session});

  final Session session;

  @override
  State<MyBoardsScreen> createState() => _MyBoardsScreenState();
}

class _MyBoardsScreenState extends State<MyBoardsScreen> {
  Session get session => widget.session;

  @override
  void initState() {
    super.initState();
    session.favorites.renew();
  }

  Future<void> _tell(BuildContext context, Future<String?> change) async {
    final refusal = await change;
    if (refusal != null && context.mounted) toast(context, refusal);
  }

  @override
  Widget build(BuildContext context) {
    final favorites = session.favorites;
    return Scaffold(
      appBar: AppBar(title: const Text('내 게시판')),
      body: ListenableBuilder(
        listenable: favorites,
        builder: (context, _) {
          final picks = favorites.picks.where(opensHere).toList();
          final groups = favorites.groups;
          if (picks.isEmpty && groups == null && favorites.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (picks.isEmpty && groups == null && favorites.error != null) {
            return Center(
                child: OpenFailure(favorites.error!,
                    onRetry: () => setState(() {
                          favorites.renew();
                        })));
          }
          return ReorderableListView(
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              final order = [...picks];
              order.insert(to, order.removeAt(from));
              _tell(context, favorites.arrange(order));
            },
            header: picks.isEmpty
                ? Padding(
                    padding: const EdgeInsets.fromLTRB(32, 24, 32, 12),
                    child: Center(
                        heightFactor: 1,
                        child: WordText(
                            groups == null
                                ? '게시판을 열고 오른쪽 위 ☆을 누르면 여기에 모입니다.'
                                : '아래에서 켜거나 게시판의 ☆을 누르면 모입니다.',
                            textAlign: TextAlign.center)),
                  )
                : null,
            footer: groups == null ? null : _menu(context, groups),
            children: [
              for (final (i, pick) in picks.indexed) _tile(context, i, pick),
            ],
          );
        },
      ),
    );
  }

  /// 메뉴의 묶음마다 스위치를 한 줄에 둘씩. 글자를 크게 보면 하나씩.
  Widget _menu(BuildContext context, List<MenuPickGroup> groups) {
    final theme = Theme.of(context);
    final columns = MediaQuery.textScalerOf(context).scale(14) > 18 ? 1 : 2;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('메뉴', style: theme.textTheme.titleMedium),
        for (final (name, all) in groups)
          if (all.where(opensHere).toList() case final picks
              when picks.isNotEmpty) ...[
            const SizedBox(height: 12),
            if (name != null)
              Text(name,
                  style: theme.textTheme.bodySmall
                      ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
            for (var i = 0; i < picks.length; i += columns)
              Row(children: [
                for (var j = i; j < i + columns; j++) ...[
                  if (j > i) const SizedBox(width: 20),
                  Expanded(
                      child: j < picks.length
                          ? _switch(context, picks[j])
                          : const SizedBox.shrink()),
                ],
              ]),
          ],
      ]),
    );
  }

  Widget _switch(BuildContext context, MenuPick pick) {
    void turn() => _tell(context, session.favorites.turn(pick));
    return MergeSemantics(
      child: InkWell(
        onTap: turn,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(children: [
            Expanded(
                child: Text(pick.name,
                    maxLines: 2, overflow: TextOverflow.ellipsis)),
            const SizedBox(width: 8),
            SizedBox(
              width: 38,
              child: FittedBox(
                child: Switch(
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  value: session.favorites.has(pick),
                  onChanged: (_) => turn(),
                ),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _tile(BuildContext context, int i, MenuPick pick) => ListTile(
        key: ValueKey(pick.code ?? pick.key),
        contentPadding: const EdgeInsets.only(left: 4, right: 4),
        leading: ReorderableDragStartListener(
          index: i,
          child: const SizedBox.square(
              dimension: 48,
              child: Icon(Icons.drag_handle, semanticLabel: '순서 바꾸기')),
        ),
        horizontalTitleGap: 4,
        title: Text(pick.name),
        onTap: () => Navigator.of(context).push(MaterialPageRoute(
            builder: (_) => pick.code == null
                ? shortcutScreens[pick.key]!(session)
                : ArticleListScreen(
                    session: session,
                    board: BoardItem(pick.code!, pick.name)))),
        trailing: IconButton(
          tooltip: '${pick.name} 빼기',
          icon: const Icon(Icons.close),
          onPressed: () => _tell(context, session.favorites.turn(pick)),
        ),
      );
}
