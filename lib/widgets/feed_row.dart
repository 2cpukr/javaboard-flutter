import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../read_posts.dart';
import '../screens/article_screen.dart';
import 'read_mark.dart';

/// 글 목록 한 줄(첫 화면·게시판 목록이 함께 씀): 위 줄은 제목과 댓글 수, 아래 줄은 [meta].
/// 공지는 옅은 바탕에 정보(i) 아이콘, 답글은 들여 쓰고 ↳. 회원 레벨은 보이지 않습니다.
class ArticleTile extends StatelessWidget {
  const ArticleTile({
    super.key,
    required this.title,
    required this.meta,
    this.onTap,
    this.comments = 0,
    this.secret = false,
    this.notice = false,
    this.depth = 0,
    this.trailing,
    this.titleLines = 1,
    this.category,
    this.read,
  });

  final String title;
  final Widget meta;

  /// 제목 앞의 분류 이름.
  final String? category;

  /// 누르면 할 일. null이면 누를 수 없음(한줄 게시판).
  final VoidCallback? onTap;
  final int comments;

  /// 읽은 글이면 그 기록(제목이 흐려지고 새 댓글 수가 보임).
  final ReadPost? read;
  final bool secret;
  final bool notice;
  final int depth;

  /// 제목 줄 수(한줄 게시판은 글 전체가 제목이라 여러 줄).
  final int titleLines;

  /// 줄 끝에 붙는 것(스킨 딱지, 내 한줄 글 메뉴 등).
  final Widget? trailing;

  /// 눈에 띄어야 하는 줄(공지, 찾아온 댓글, 순위의 내 줄)의 옅은 바탕.
  static Color faintTone(BuildContext context) =>
      Theme.of(context).colorScheme.secondaryContainer.withValues(alpha: 0.35);

  /// 아래 줄 글자 모양: 작고 흐린 회색.
  static TextStyle? metaStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = metaStyle(context)?.color;
    return Material(
      color: notice ? faintTone(context) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.fromLTRB(
              16.0 + 14 * depth.clamp(0, 4), 9, trailing == null ? 16 : 8, 9),
          decoration: BoxDecoration(
            border:
                Border(bottom: BorderSide(color: colors.surfaceContainerHigh)),
          ),
          child: Row(children: [
            if (depth > 0)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: Icon(Icons.subdirectory_arrow_right,
                    size: 16, semanticLabel: '답글', color: muted),
              ),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      if (notice)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Icon(Icons.info_outline,
                              size: 18,
                              semanticLabel: '공지',
                              color: colors.primary),
                        ),
                      if (secret)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: Icon(Icons.lock_outline,
                              size: 15, semanticLabel: '비밀글', color: muted),
                        ),
                      if (category != null) CategoryMark(category!),
                      Expanded(
                        child: Text(title,
                            maxLines: titleLines,
                            overflow: TextOverflow.ellipsis,
                            style: postTitleStyle(
                                context, theme.textTheme.bodyLarge,
                                read: read != null)),
                      ),
                      CommentCount(comments,
                          read: read, style: theme.textTheme.bodyMedium),
                    ]),
                    const SizedBox(height: 2),
                    DefaultTextStyle.merge(
                        style: metaStyle(context), child: meta),
                  ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// 제목 앞의 분류 이름(글 목록, 갤러리 카드).
class CategoryMark extends StatelessWidget {
  const CategoryMark(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 120),
          child: DecoratedBox(
            decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(4)),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
              child: Text(name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: ArticleTile.metaStyle(context)),
            ),
          ),
        ),
      );
}

/// 첫 화면의 글 한 줄: 아래 줄은 게시판(대표 색)·글쓴이·날짜. 누르면 그 글을 엽니다.
class FeedRow extends StatelessWidget {
  const FeedRow({
    super.key,
    required this.session,
    required this.boardCode,
    required this.boardName,
    required this.article,
  });

  /// GET /api/v1/home의 recent·popular 한 줄({boardCode, boardName, article}).
  factory FeedRow.fromHome(Session session, Map<String, dynamic> row,
          {Key? key}) =>
      FeedRow(
        key: key,
        session: session,
        boardCode: row['boardCode'] as String,
        boardName: (row['boardName'] as String?) ?? '',
        article: row['article'] as Map<String, dynamic>,
      );

  final Session session;
  final String boardCode;
  final String boardName;

  /// 글 요약(id, title, author, date, comments, secret).
  final Map<String, dynamic> article;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final id = (article['id'] as num).toInt();
    return ReadBuilder(
        reads: session.reads,
        post: id,
        builder: (context, read) => ArticleTile(
              read: read,
              title: '${article['title']}',
              comments: (article['comments'] as num?)?.toInt() ?? 0,
              secret: article['secret'] == true,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => ArticleScreen(
                    session: session, boardCode: boardCode, articleId: id),
              )),
              meta: Text.rich(
                TextSpan(children: [
                  if (boardName.isNotEmpty)
                    TextSpan(
                        text: '$boardName  ',
                        style: TextStyle(color: colors.primary)),
                  TextSpan(
                      text:
                          '${article['author'] ?? ''}  ${article['date'] ?? ''}'),
                ]),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ));
  }
}

/// 목록·글 보기 아래 줄의 수 하나: 작은 아이콘과 수(추천은 엄지). 읽어 주는 기능에는 "추천 3"처럼.
class MetaCount extends StatelessWidget {
  const MetaCount(this.icon, this.label, this.count, {super.key});

  /// 추천 수.
  const MetaCount.recommends(int count, {Key? key})
      : this(Icons.thumb_up_outlined, '추천', count, key: key);

  final IconData icon;
  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style;
    return Semantics(
      label: '$label $count',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(left: 8),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: (style.fontSize ?? 12) + 1, color: style.color),
          const SizedBox(width: 2),
          Text('$count'),
        ]),
      ),
    );
  }
}
