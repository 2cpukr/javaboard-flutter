import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../member/member_name.dart';
import '../widgets/faint_color.dart';
import '../widgets/linked_text.dart';
import 'article_models.dart';
import 'board_models.dart';
import 'comment_media.dart';
import 'feed_row.dart';
import 'read_mark.dart';
import 'written_at.dart';

/// 글 보기의 댓글 한 줄: 이름과 시각, 답글 아이콘과 ⋮ 메뉴, 내용, 사진이나 동영상.
class CommentRow extends StatelessWidget {
  const CommentRow(
    this.comment, {
    super.key,
    required this.session,
    required this.board,
    required this.photoPath,
    required this.about,
    required this.besideIcon,
    required this.isNew,
    required this.chosen,
    required this.onChoose,
    required this.onReply,
    required this.menu,
  });

  final Comment comment;
  final Session session;
  final BoardItem board;

  /// 댓글 사진([Comment.imageId])의 주소.
  final String photoPath;

  /// 이름을 눌러 쓰는 쪽지에 넣을 글 제목. 넣지 않는 게시판이면 null.
  final String? about;

  /// 닉네임 아이콘 옆에 닉네임도 보일지.
  final bool besideIcon;

  /// 지난번에 읽은 뒤에 달린 댓글인지("N").
  final bool isNew;

  /// 질문답변에서 채택된 답변인지.
  final bool chosen;

  /// 이 댓글을 답변으로 채택하기. 채택할 수 없으면 null.
  final VoidCallback? onChoose;

  /// 답글을 쓸 수 없으면 null.
  final VoidCallback? onReply;

  /// ⋮ 메뉴(값, 이름, 할 일). 비었으면 ⋮도 없습니다.
  final List<(String, String, VoidCallback)> menu;

  @override
  Widget build(BuildContext context) {
    final c = comment;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final small = ArticleTile.metaStyle(context);
    // 로그인하면 이름 줄이 누르기 좋게 48로 높아져, 위아래 여백을 그만큼 줄입니다.
    final roomy = (session.signedIn || c.author.bySite) && !c.deleted;
    return Container(
      padding: EdgeInsets.fromLTRB(c.reply ? 12 : 0, roomy ? 0 : 8, 0, 8),
      decoration: BoxDecoration(
        border: Border(
          left: c.reply
              ? BorderSide(color: colors.outlineVariant)
              : BorderSide.none,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!c.deleted)
            Row(children: [
              if (c.secret)
                Padding(
                  padding: const EdgeInsets.only(right: 4),
                  child: Icon(Icons.lock_outline,
                      size: 14, semanticLabel: '비밀글', color: small?.color),
                ),
              // 이름과 그 표시는 왼쪽, 시각은 오른쪽 버튼 바로 앞(글이 먼저 읽히게).
              // 긴 이름이나 큰 글자로 한 줄에 다 안 들어가면 시각을 다음 줄로 내립니다.
              Expanded(
                child: Wrap(
                    alignment: WrapAlignment.spaceBetween,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: MemberName(c.author,
                              writerMark: c.byWriter,
                              api: session.api,
                              signedIn: session.signedIn,
                              session: session,
                              board: board,
                              about: about,
                              besideIcon: besideIcon,
                              roomy: true,
                              style: small?.copyWith(
                                  fontWeight: FontWeight.w600,
                                  color: colors.onSurface)),
                        ),
                        if (isNew) const NewMark('N', label: '새 댓글'),
                        if (chosen)
                          Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Text('채택된 답변',
                                style: small?.copyWith(
                                    color: colors.primary,
                                    fontWeight: FontWeight.w600)),
                          ),
                      ]),
                      Text(
                          '${c.edited ? '수정됨  ' : ''}${withoutThisYear(c.writtenAt)}',
                          style:
                              small?.copyWith(color: faintTextColor(context))),
                    ]),
              ),
              if (onChoose != null)
                TextButton(
                  onPressed: onChoose,
                  style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  child: Text('채택',
                      style: small?.copyWith(
                          color: colors.primary, fontWeight: FontWeight.w600)),
                ),
              if (onReply != null)
                _CommentIcon(
                  icon: Icons.reply,
                  tooltip: '답글',
                  onTap: onReply!,
                ),
              if (menu.isNotEmpty)
                PopupMenuButton<String>(
                  tooltip: '댓글 메뉴',
                  padding: EdgeInsets.zero,
                  iconSize: 18,
                  style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap),
                  icon: Icon(Icons.more_vert, color: small?.color),
                  onSelected: (key) => menu.firstWhere((m) => m.$1 == key).$3(),
                  itemBuilder: (_) => [
                    for (final (key, label, _) in menu)
                      PopupMenuItem(value: key, child: Text(label)),
                  ],
                ),
            ]),
          if (!roomy) const SizedBox(height: 4),
          if (c.deleted || c.hidden)
            Text(c.deleted ? '삭제된 댓글입니다.' : '비밀글입니다.',
                style: theme.textTheme.bodyMedium
                    ?.copyWith(color: theme.disabledColor))
          else
            SelectionArea(
              child: LinkedText(linkParts(c.content),
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(fontSize: 15, height: 1.5)),
            ),
          if (c.imageId != null && !c.deleted && !c.hidden)
            CommentPhoto(api: session.api, address: photoPath),
          if (c.video != null && !c.deleted && !c.hidden)
            CommentVideoView(api: session.api, video: c.video!),
        ],
      ),
    );
  }
}

/// 댓글 줄 오른쪽의 작은 아이콘 버튼(답글). 이름은 길게 누르면 보입니다.
class _CommentIcon extends StatelessWidget {
  const _CommentIcon(
      {required this.icon, required this.tooltip, required this.onTap});

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      iconSize: 18,
      style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap),
      color: ArticleTile.metaStyle(context)?.color,
      icon: Icon(icon),
      onPressed: onTap,
    );
  }
}
