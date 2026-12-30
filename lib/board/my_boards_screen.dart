import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/open_failure.dart';
import '../widgets/toast.dart';
import '../widgets/word_text.dart';
import 'board_models.dart';

/// 마이페이지의 "내 게시판": 끌어서 순서를 바꾸고, ×로 뺍니다. 넣는 것은 게시판의 별입니다.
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
          final boards = favorites.boards;
          if (boards.isEmpty && favorites.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (boards.isEmpty && favorites.error != null) {
            return Center(
                child: OpenFailure(favorites.error!,
                    onRetry: () => setState(() {
                          favorites.renew();
                        })));
          }
          if (boards.isEmpty) {
            return const Padding(
              padding: EdgeInsets.fromLTRB(32, 40, 32, 12),
              child: Center(
                  heightFactor: 1,
                  child: WordText('게시판을 열고 오른쪽 위 ☆을 누르면 여기에 모입니다.',
                      textAlign: TextAlign.center)),
            );
          }
          return ReorderableListView(
            buildDefaultDragHandles: false,
            onReorderItem: (from, to) {
              final order = [...boards];
              order.insert(to, order.removeAt(from));
              _tell(context, favorites.arrange(order));
            },
            children: [
              for (final (i, board) in boards.indexed) _tile(context, i, board),
            ],
          );
        },
      ),
    );
  }

  Widget _tile(BuildContext context, int i, BoardItem board) => ListTile(
        key: ValueKey(board.code),
        contentPadding: const EdgeInsets.only(left: 4, right: 4),
        leading: ReorderableDragStartListener(
          index: i,
          child: const SizedBox.square(
              dimension: 48,
              child: Icon(Icons.drag_handle, semanticLabel: '순서 바꾸기')),
        ),
        horizontalTitleGap: 4,
        title: Text(board.name),
        trailing: IconButton(
          tooltip: '${board.name} 빼기',
          icon: const Icon(Icons.close),
          onPressed: () => _tell(context, session.favorites.toggle(board)),
        ),
      );
}
