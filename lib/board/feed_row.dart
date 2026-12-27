import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../member/member_name.dart';
import '../widgets/word_text.dart';
import 'article_screen.dart';
import 'read_mark.dart';
import 'read_posts.dart';

/// 글 목록 한 줄(첫 화면·게시판 목록이 함께 씀): 위는 제목(두 줄까지)과 댓글 수, 아래 줄은 [meta].
/// 높이는 늘 제목이 두 줄인 글과 같고, 제목이 한 줄이면 가운데로 모읍니다.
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
    this.whole = false,
    this.category,
    this.mark,
    this.read,
  });

  final String title;
  final Widget meta;

  /// 제목 앞의 분류 이름.
  final String? category;

  /// 아래 줄 오른쪽 끝의 작은 표시(스킨이 붙인 "보류", "채택 완료").
  final String? mark;

  /// 누르면 할 일. null이면 누를 수 없음(한줄 게시판).
  final VoidCallback? onTap;
  final int comments;

  /// 읽은 글이면 그 기록(제목이 흐려지고 새 댓글 수가 보임).
  final ReadPost? read;
  final bool secret;
  final bool notice;
  final int depth;

  /// 글 전체가 제목인 줄(한줄 게시판): 네 줄까지 보이고, 높이는 글 길이만큼입니다.
  final bool whole;

  /// 줄 끝에 붙는 것(내 한줄 글 메뉴).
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

  /// 아래 줄의 높이. 닉네임 아이콘이나 작은 표시가 있는 줄도 없는 줄과 같습니다.
  static double _metaLine(BuildContext context) => math.max(
      MemberName.iconHeight,
      MediaQuery.textScalerOf(context).scale(12) * 4 / 3 + 4);

  /// [whole]이 아닌 줄의 높이: 제목 두 줄과 아래 줄, 위아래 여백과 선.
  static double height(BuildContext context) =>
      (PostHeading.lineHeight(context) * 2 + _metaLine(context))
          .ceilToDouble() +
      17;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final column = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostHeading(title,
              lines: whole ? 4 : 2,
              comments: comments,
              read: read,
              reply: depth > 0,
              notice: notice,
              secret: secret,
              category: category),
          SizedBox(
            height: _metaLine(context),
            child: Row(children: [
              Expanded(
                  child: DefaultTextStyle.merge(
                      style: metaStyle(context), child: meta)),
              if (mark != null)
                Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: SmallMark(mark!)),
            ]),
          ),
        ]);
    return Material(
      color: notice ? faintTone(context) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: whole ? null : height(context),
          padding: EdgeInsets.fromLTRB(
              16.0 + 14 * depth.clamp(0, 4), 9, trailing == null ? 16 : 8, 7),
          decoration: BoxDecoration(
            border:
                Border(bottom: BorderSide(color: colors.surfaceContainerHigh)),
          ),
          child: Row(children: [
            Expanded(child: column),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// 목록의 글 제목(글 한 줄, 갤러리 카드): 앞에 아이콘과 분류, 뒤에 댓글 수. 제목은 [lines]줄까지.
class PostHeading extends StatelessWidget {
  const PostHeading(
    this.title, {
    super.key,
    this.lines = 2,
    this.comments = 0,
    this.read,
    this.reply = false,
    this.notice = false,
    this.secret = false,
    this.category,
  });

  final String title;
  final int lines;
  final int comments;
  final ReadPost? read;
  final bool reply;
  final bool notice;
  final bool secret;
  final String? category;

  static const _size = 16.0;
  static const _line = 1.35;

  /// 제목 한 줄의 높이(폰의 글자 크기 설정을 따라 커짐).
  static double lineHeight(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(_size) * _line;

  /// 목록 제목의 글자 모양(글, 알림, 쪽지).
  static TextStyle? textStyle(BuildContext context) => Theme.of(context)
      .textTheme
      .bodyLarge
      ?.copyWith(fontSize: _size, height: _line, letterSpacing: 0);

  /// 영문과 한글의 글꼴이 달라도 줄 높이가 같게.
  static const strut =
      StrutStyle(fontSize: _size, height: _line, forceStrutHeight: true);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    // 앞의 것은 제목 첫 줄의 가운데에.
    Widget onFirstLine(Widget child, {double right = 0}) => SizedBox(
        height: lineHeight(context),
        child: Padding(
            padding: EdgeInsets.only(right: right),
            child: Align(widthFactor: 1, child: child)));
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (reply)
        onFirstLine(
            Icon(Icons.subdirectory_arrow_right,
                size: 16, semanticLabel: '답글', color: muted),
            right: 6),
      if (notice)
        onFirstLine(
            Icon(Icons.info_outline,
                size: 18,
                semanticLabel: '공지',
                color: theme.colorScheme.primary),
            right: 6),
      if (secret)
        onFirstLine(
            Icon(Icons.lock_outline,
                size: 15, semanticLabel: '비밀글', color: muted),
            right: 4),
      if (category != null) onFirstLine(CategoryMark(category!)),
      Expanded(
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Expanded(
                child: WordText(title,
                    maxLines: lines,
                    strut: strut,
                    style: postTitleStyle(context, textStyle(context),
                        read: read != null)),
              ),
              CommentCount(comments,
                  read: read, style: theme.textTheme.bodyMedium),
            ]),
      ),
    ]);
  }
}

/// 작은 회색 표시 하나(분류 이름, 스킨이 붙인 "보류").
class SmallMark extends StatelessWidget {
  const SmallMark(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surfaceContainerHigh,
            borderRadius: BorderRadius.circular(4)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: ArticleTile.metaStyle(context)),
        ),
      );
}

/// 알림·쪽지 목록의 두 줄: 위는 글 목록과 같은 모양의 제목, 아래는 작고 흐린 [meta](가운뎃점으로 이음).
class TwoLines extends StatelessWidget {
  const TwoLines(
    this.title, {
    super.key,
    required this.meta,
    this.strong = false,
    this.lines = 1,
    this.mark,
    this.semanticsLabel,
  });

  final String title;
  final List<String> meta;

  /// 굵은 제목(안 읽음).
  final bool strong;

  /// 제목 줄 수. null이면 자르지 않습니다.
  final int? lines;

  /// 제목 바로 뒤의 작은 표시.
  final Widget? mark;

  /// 제목 대신 읽어 줄 말.
  final String? semanticsLabel;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Flexible(
              child: Text(
                title,
                semanticsLabel: semanticsLabel,
                maxLines: lines,
                overflow: lines == null ? null : TextOverflow.ellipsis,
                strutStyle: PostHeading.strut,
                style: PostHeading.textStyle(context)?.copyWith(
                    fontWeight: strong ? FontWeight.w600 : FontWeight.normal),
              ),
            ),
            if (mark != null)
              Padding(padding: const EdgeInsets.only(left: 3), child: mark),
          ]),
          SizedBox(
            height: ArticleTile._metaLine(context),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(
                meta.join(' · '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: ArticleTile.metaStyle(context),
              ),
            ),
          ),
        ],
      );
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
          child: SmallMark(name),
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
                    session: session,
                    boardCode: boardCode,
                    boardName: boardName,
                    articleId: id),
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
