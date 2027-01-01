import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../member/member_name.dart';
import '../widgets/faint_color.dart';
import '../widgets/word_text.dart';
import 'article_screen.dart';
import 'read_mark.dart';
import 'read_posts.dart';

/// 글 목록 한 줄(첫 화면·게시판 목록이 함께 씀): 위는 제목(두 줄까지)과 댓글 수, 아래 줄은 [meta].
/// 줄 사이에 선이 없고, 높이는 제목 길이만큼입니다(사용자 결정 2026-12-27, 휴대폰 웹과 같음).
/// 답글은 들여 쓰고 ↳, 공지는 [NoticeRow]. 회원 레벨은 보이지 않습니다.
class ArticleTile extends StatelessWidget {
  const ArticleTile({
    super.key,
    required this.title,
    required this.meta,
    this.onTap,
    this.comments = 0,
    this.secret = false,
    this.confirmedAd = false,
    this.paid = false,
    this.notice = false,
    this.depth = 0,
    this.trailing,
    this.whole = false,
    this.category,
    this.mark,
    this.read,
    this.past,
  });

  final String title;
  final Widget meta;

  /// 제목 앞의 분류 이름.
  final String? category;

  /// 아래 줄 오른쪽 끝의 작은 표시(스킨이 붙인 "보류", 질문에 건 "10P").
  final Widget? mark;

  /// 누르면 할 일. null이면 누를 수 없음(한줄 게시판).
  final VoidCallback? onTap;
  final int comments;

  /// 읽은 글이면 그 기록(제목이 흐려지고 새 댓글 수가 보임).
  final ReadPost? read;

  /// 지나간 글(중고장터의 완료·보류·미판매)이면 그 표시: 줄 전체가 흐리고 제목 앞에 [PastBox].
  final PastBox? past;
  final bool secret;

  /// 관리자가 광고로 확인한 글: 자물쇠 대신 "광고", 흐린 제목에 취소선(웹과 같음).
  final bool confirmedAd;

  /// 값을 내고 맨 위에 보이는 글: 제목 앞에 [PaidMark].
  final bool paid;

  /// 공지: 제목 앞에 [NoticeMark].
  final bool notice;
  final int depth;

  /// 글 전체가 제목인 줄(한줄 게시판): 네 줄까지 보이고, 높이는 글 길이만큼입니다.
  final bool whole;

  /// 줄 끝에 붙는 것(내 한줄 글 메뉴).
  final Widget? trailing;

  /// 눈에 띄어야 하는 줄(찾아온 댓글, 순위의 내 줄)의 옅은 바탕.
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

  @override
  Widget build(BuildContext context) {
    final column = Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PostHeading(title,
              lines: whole ? 4 : 2,
              comments: comments,
              read: read,
              reply: depth > 0,
              secret: secret,
              confirmedAd: confirmedAd,
              paid: paid,
              notice: notice,
              past: past,
              category: category),
          SizedBox(
            height: _metaLine(context),
            child: Row(children: [
              Expanded(
                  child: DefaultTextStyle.merge(
                      style: past == null
                          ? metaStyle(context)
                          : metaStyle(context)
                              ?.copyWith(color: faintColor(context)),
                      child: meta)),
              if (mark != null)
                Padding(padding: const EdgeInsets.only(left: 8), child: mark),
            ]),
          ),
        ]);
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
              16.0 + 14 * depth.clamp(0, 4), 8, trailing == null ? 16 : 8, 6),
          child: Row(children: [
            Expanded(child: column),
            if (trailing != null) trailing!,
          ]),
        ),
      ),
    );
  }
}

/// 공지 표시: 웹과 같은 i. 목록과 첫 화면의 공지 제목 앞에 같은 것을 씁니다(사용자 결정 2026-12-29).
class NoticeMark extends StatelessWidget {
  const NoticeMark({super.key});

  @override
  Widget build(BuildContext context) => Icon(Icons.info_outline,
      size: 17,
      semanticLabel: '공지',
      color: Theme.of(context).colorScheme.primary);
}

/// 목록의 글 제목(글 한 줄, 갤러리 카드): 앞에 아이콘과 분류, 마지막 낱말 바로 뒤에 댓글 수. 제목은 [lines]줄까지.
class PostHeading extends StatelessWidget {
  const PostHeading(
    this.title, {
    super.key,
    this.lines = 2,
    this.comments = 0,
    this.read,
    this.reply = false,
    this.secret = false,
    this.confirmedAd = false,
    this.paid = false,
    this.notice = false,
    this.past,
    this.category,
  });

  final String title;
  final int lines;
  final int comments;
  final ReadPost? read;
  final bool reply;
  final bool secret;

  /// 관리자가 광고로 확인한 글: 자물쇠 대신 "광고", 흐린 제목에 취소선(웹과 같음).
  final bool confirmedAd;
  final bool paid;
  final bool notice;
  final PastBox? past;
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
      if (notice) onFirstLine(const NoticeMark(), right: 4),
      if (paid) onFirstLine(const PaidMark(), right: 6),
      if (past != null) onFirstLine(past!, right: 6),
      if (confirmedAd)
        onFirstLine(const AdMark(), right: 4)
      else if (secret)
        onFirstLine(
            Icon(Icons.lock_outline,
                size: 15, semanticLabel: '비밀글', color: muted),
            right: 4),
      if (category != null) onFirstLine(CategoryMark(category!)),
      Expanded(
        child: WordText(title,
            maxLines: lines,
            strut: strut,
            tail: CommentCount(comments, read: read, faint: past != null)
                .tail(context),
            struck: confirmedAd,
            style: postTitleStyle(context, textStyle(context),
                read: read != null || past != null || confirmedAd)),
      ),
    ]);
  }
}

/// 지나간 글의 상태: 가는 테두리의 정사각형 상자에 글자 하나(완, 보, 미, 재). 읽은 글과 구별하는 아주 흐린
/// 표시이고 낭독기는 [label]을 읽습니다(사용자 결정 2026-12-30, 웹과 같음).
class PastBox extends StatelessWidget {
  const PastBox(this.letter, {super.key, required this.label});

  final String letter;
  final String label;

  @override
  Widget build(BuildContext context) =>
      _FaintBox(letter, label: label, width: 20);
}

/// 값을 내고 목록 맨 위에 보이는 글의 "광고": [PastBox]와 같은 흐린 상자(사용자 결정 2027-01-01, 웹과 같음).
/// 광고로 걸린 글의 [AdMark]와 다릅니다.
class PaidMark extends StatelessWidget {
  const PaidMark({super.key});

  @override
  Widget build(BuildContext context) => const _FaintBox('광고');
}

class _FaintBox extends StatelessWidget {
  const _FaintBox(this.text, {this.label, this.width});

  final String text;
  final String? label;

  /// 없으면 글자에 맞춥니다.
  final double? width;

  @override
  Widget build(BuildContext context) {
    final color = faintColor(context);
    return Container(
      width: width,
      height: 20,
      alignment: width == null ? null : Alignment.center,
      padding: width == null
          ? const EdgeInsets.symmetric(horizontal: 5, vertical: 3.5)
          : null,
      decoration: BoxDecoration(
          border: Border.all(color: color.withValues(alpha: color.a * 0.4)),
          borderRadius: BorderRadius.circular(3)),
      child: Text(text,
          semanticsLabel: label,
          textScaler: TextScaler.noScaling,
          style: TextStyle(
              fontSize: 11,
              height: 1,
              fontWeight: FontWeight.w500,
              color: color.withValues(alpha: color.a * 0.75))),
    );
  }
}

/// 관리자가 광고로 확인한 글의 표시(목록과 글 보기의 제목 앞, 자물쇠 대신). 제목과 취소선처럼 흐립니다(사용자 결정 2027-01-01).
class AdMark extends StatelessWidget {
  const AdMark({super.key});

  @override
  Widget build(BuildContext context) =>
      SmallMark('광고', color: faintColor(context));
}

/// 작은 회색 표시 하나(분류 이름, 스킨이 붙인 "보류").
class SmallMark extends StatelessWidget {
  const SmallMark(this.text, {super.key, this.color});

  final String text;

  /// 글자 색. 없으면 아래 줄의 글자와 같습니다.
  final Color? color;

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
              style: ArticleTile.metaStyle(context)?.copyWith(color: color)),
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
                meta.join('   '),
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

  /// 글 요약(id, title, author, date, comments, secret, notice).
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
              confirmedAd: article['confirmedAd'] == true,
              notice: article['notice'] == true,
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
