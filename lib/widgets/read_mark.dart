import 'package:flutter/material.dart';

import '../read_posts.dart';

/// 글 목록 한 줄을 읽은 글 기록과 함께 그립니다. 글을 읽고 돌아오면 그 줄이 바로 바뀝니다.
/// [builder]의 read는 읽은 적이 없으면 null.
class ReadBuilder extends StatelessWidget {
  const ReadBuilder(
      {super.key,
      required this.reads,
      required this.post,
      required this.builder});

  final ReadPosts reads;
  final int post;
  final Widget Function(BuildContext context, ReadPost? read) builder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
      listenable: reads,
      builder: (context, _) => builder(context, reads[post]));
}

/// 목록의 제목 글자: 읽은 글은 연한 회색(사용자가 고른 모양, 웹보다 연함).
TextStyle? postTitleStyle(BuildContext context, TextStyle? style,
        {required bool read}) =>
    read
        ? style?.copyWith(
            color:
                Theme.of(context).colorScheme.outline.withValues(alpha: 0.72))
        : style;

/// 목록의 댓글 수. 읽은 뒤 댓글이 늘었으면 뒤에 같은 색의 굵은 "+3".
class CommentCount extends StatelessWidget {
  const CommentCount(this.count, {super.key, this.read, this.style});

  final int count;
  final ReadPost? read;

  /// 수의 글자 모양(색은 대표 색).
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (count <= 0) return const SizedBox.shrink();
    final since = read == null ? 0 : count - read!.comments;
    final shown = style?.copyWith(color: Theme.of(context).colorScheme.primary);
    return Padding(
      padding: const EdgeInsets.only(left: 8),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('$count', semanticsLabel: '댓글 $count', style: shown),
        if (since > 0) ...[
          const SizedBox(width: 5),
          Text('+$since',
              semanticsLabel: '새 댓글 $since',
              style: shown?.copyWith(fontWeight: FontWeight.w700)),
        ],
      ]),
    );
  }
}

/// 글 보기의 새 댓글 표시: 빨간 바탕의 작은 흰 글자(웹의 "N"과 같은 모양).
class NewMark extends StatelessWidget {
  const NewMark(this.text, {super.key, required this.label});

  final String text;

  /// 읽어 주는 말.
  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
            color: const Color(0xFFE11D48),
            borderRadius: BorderRadius.circular(4)),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(text,
              semanticsLabel: label,
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  height: 1.45)),
        ),
      );
}
