import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_body.dart';
import '../board/article_screen.dart';
import '../message/message_screen.dart';
import '../point/points_screen.dart';

/// 서버가 알려 준 곳(알림·신고 내역의 kind, boardCode, articleId, commentId, messageId, link)을 엽니다.
/// 앱에 화면이 있으면 그 화면으로(댓글이면 그 댓글 자리로), 없으면 웹으로 엽니다.
Future<void> openDestination(
    BuildContext context, Session session, Map<String, dynamic> to) async {
  final board = to['boardCode'] as String?;
  final article = (to['articleId'] as num?)?.toInt();
  final message = (to['messageId'] as num?)?.toInt();
  final screen = switch (to['kind']) {
    'ARTICLE' when board != null && article != null => ArticleScreen(
        session: session,
        boardCode: board,
        articleId: article,
        commentId: (to['commentId'] as num?)?.toInt()),
    'MESSAGE' when message != null =>
      MessageScreen(session: session, id: message),
    'POINTS' => PointsScreen(session: session),
    _ => null,
  };
  if (screen != null) {
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));
  } else if (to['link'] is String) {
    await openLink(session.api, to['link'] as String);
  }
}
