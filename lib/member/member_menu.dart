import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../board/article_list_screen.dart';
import '../board/board_models.dart';
import '../message/message_write_screen.dart';
import '../point/point_gift_screen.dart';
import '../widgets/toast.dart';
import 'member_blocks.dart';
import 'member_models.dart';
import 'profile_dialog.dart';

/// 닉네임을 눌렀을 때의 회원 메뉴(웹과 같음): 프로필 보기, 쪽지 쓰기,
/// 포인트 선물하기(켜졌을 때), 이 게시판에서 작성글 보기, 차단하기. 나 자신에게는
/// 쪽지·선물·차단이 없고, [about](글 제목)을 주면 쪽지 제목에 넣습니다. 차단하기는 지금 차단 조건을 채울 때만 보입니다.
Future<void> showMemberMenu(
    BuildContext context, Session session, Author author,
    {BoardItem? board, String? about}) async {
  final me = author.name == session.nickname;
  final blockCheck = me || author.key == null
      ? Future.value(BlockCheck.off)
      : BlockCheck.load(session, member: author.key);
  var cost = 0;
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
            title: const Text('쪽지 쓰기'),
            onTap: () => Navigator.of(context).pop('message'),
          ),
        if (!me && session.pointGift)
          ListTile(
            leading: const Icon(Icons.redeem_outlined),
            title: const Text('포인트 선물하기'),
            onTap: () => Navigator.of(context).pop('gift'),
          ),
        if (board != null)
          ListTile(
            leading: const Icon(Icons.article_outlined),
            title: const Text('작성글 보기'),
            onTap: () => Navigator.of(context).pop('posts'),
          ),
        FutureBuilder<BlockCheck>(
          future: blockCheck,
          builder: (context, snap) {
            final check = snap.data;
            if (check == null || !check.allowed) return const SizedBox.shrink();
            cost = check.cost;
            return ListTile(
              leading: const Icon(Icons.block),
              title: const Text('차단하기'),
              onTap: () => Navigator.of(context).pop('block'),
            );
          },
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
          builder: (_) => MessageWriteScreen(
              session: session, toKey: author.key, title: about)));
    case 'gift':
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => PointGiftScreen(session: session, to: author.name)));
    case 'posts':
      await Navigator.of(context).push(MaterialPageRoute(
          builder: (_) => ArticleListScreen(
              session: session, board: board!, author: author)));
    case 'block':
      if (!await confirmBlock(context, author.name, cost)) return;
      try {
        await session.api
            .post('/api/v1/messages/blocks', {'nickname': author.name});
        if (context.mounted) toast(context, '차단했습니다. 새로 고치면 내용이 가려집니다.');
      } catch (e) {
        if (context.mounted) toast(context, '$e');
      }
  }
}
