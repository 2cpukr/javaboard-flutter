import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../screens/article_screen.dart';
import '../screens/message_screen.dart';
import 'article_body.dart';

/// 서버가 알려 준 곳(알림·신고 내역의 kind, boardCode, articleId, messageId, link)을 엽니다.
/// 앱에 화면이 있으면 그 화면으로, 없으면 웹으로 엽니다.
Future<void> openDestination(
    BuildContext context, Session session, Map<String, dynamic> to) async {
  final board = to['boardCode'] as String?;
  final article = (to['articleId'] as num?)?.toInt();
  final message = (to['messageId'] as num?)?.toInt();
  if (to['kind'] == 'ARTICLE' && board != null && article != null) {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) =>
          ArticleScreen(session: session, boardCode: board, articleId: article),
    ));
  } else if (to['kind'] == 'MESSAGE' && message != null) {
    await Navigator.of(context).push(MaterialPageRoute(
      builder: (_) => MessageScreen(session: session, id: message),
    ));
  } else if (to['link'] is String) {
    await openLink(session.api, to['link'] as String);
  }
}
