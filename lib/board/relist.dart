import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../editor/article_write_screen.dart';
import '../widgets/toast.dart';
import 'article_models.dart';
import 'article_screen.dart';
import 'board_models.dart';

/// 중고장터의 끝난 글을 다시 올립니다: 지난 글로 채운 글쓰기를 열고, 올리면 새 글을 엽니다.
/// 지금 올릴 수 없으면(이미 올림, 간격이 안 지남) 까닭을 알립니다. 새 글을 올렸으면 true.
Future<bool> openRelist(BuildContext context, Session session,
    {required String boardCode,
    required String boardName,
    required int articleId}) async {
  final base = '/api/v1/boards/$boardCode';
  final BoardInfo board;
  final ArticleDetail old;
  final String note;
  try {
    // 안내를 먼저 물어, 올릴 수 없으면 거기서 멈춥니다.
    note =
        '${(await session.api.get('$base/articles/$articleId/relist'))['note']}';
    final got = await Future.wait([
      session.api.get(base),
      session.api.get('$base/articles/$articleId'),
    ]);
    board = BoardInfo.from(got[0] as Map<String, dynamic>);
    old = ArticleDetail.from(got[1] as Map<String, dynamic>);
  } catch (e) {
    if (context.mounted) toast(context, '$e');
    return false;
  }
  if (!context.mounted) return false;
  final id = await Navigator.of(context).push<int>(MaterialPageRoute(
      builder: (_) => ArticleWriteScreen(
          session: session,
          boardCode: boardCode,
          board: board,
          relisting: old,
          note: note)));
  if (id == null || !context.mounted) return false;
  await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => ArticleScreen(
          session: session,
          boardCode: boardCode,
          boardName: boardName,
          articleId: id,
          board: board)));
  return true;
}
