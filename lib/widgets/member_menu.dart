import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../screens/article_list_screen.dart';
import '../screens/message_write_screen.dart';
import 'paged_list.dart';
import 'profile_dialog.dart';

/// 닉네임을 눌렀을 때의 회원 메뉴(웹과 같음): 프로필 보기, 쪽지 보내기,
/// 이 게시판에서 쓴 글 보기, 차단. 나 자신에게는 쪽지·차단이 없습니다.
Future<void> showMemberMenu(
    BuildContext context, Session session, Author author,
    {BoardItem? board}) async {
  final me = author.name == session.nickname;
  final action = await showModalBottomSheet<String>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        ListTile(
          title:
              Text(author.name, style: Theme.of(context).textTheme.titleMedium),
        ),
        if (author.profile)
          ListTile(
            leading: const Icon(Icons.person_outline),
            title: const Text('프로필 보기'),
            onTap: () => Navigator.of(context).pop('profile'),
          ),
        if (!me)
          ListTile(
            leading: const Icon(Icons.mail_outline),
            title: const Text('쪽지 보내기'),
            onTap: () => Navigator.of(context).pop('message'),
          ),
        if (board != null)
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('쓴 글 보기'),
            onTap: () => Navigator.of(context).pop('posts'),
          ),
        if (!me)
          ListTile(
            leading: const Icon(Icons.block),
            title: const Text('차단하기'),
            onTap: () => Navigator.of(context).pop('block'),
          ),
      ]),
    ),
  );
  if (action == null || !context.mounted) return;
  switch (action) {
    case 'profile':
      await showProfileDialog(context, session.api, author);
    case 'message':
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) =>
              MessageWriteScreen(session: session, toKey: author.key)));
    case 'posts':
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ArticleListScreen(
              session: session, board: board!, author: author)));
    case 'block':
      if (!await confirm(
          context, '${author.name}님을 차단할까요? 이 회원의 쪽지를 받지 않고 글·댓글 내용이 가려집니다.',
          action: '차단')) {
        return;
      }
      try {
        await session.api
            .post('/api/v1/messages/blocks', {'nickname': author.name});
        if (context.mounted) toast(context, '차단했습니다. 새로 고치면 내용이 가려집니다.');
      } catch (e) {
        if (context.mounted) toast(context, '$e');
      }
  }
}
