import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';
import 'read_posts.dart';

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

/// 목록의 제목 글자: 읽은 글은 흐리게.
TextStyle? postTitleStyle(BuildContext context, TextStyle? style,
        {required bool read}) =>
    read ? style?.copyWith(color: faintColor(context)) : style;

/// 목록 제목 바로 뒤의 댓글 수: 위로 올린 작은 "[3]", 읽은 뒤 댓글이 늘었으면 이어서 "+2"(웹의 최신 글과 같음).
class CommentCount extends StatelessWidget {
  const CommentCount(this.count, {super.key, this.read, this.faint = false});

  final int count;
  final ReadPost? read;

  /// 지나간 글(중고장터)에서는 제목처럼 흐리게.
  final bool faint;

  int get _since => read == null ? 0 : count - read!.comments;

  static const _style =
      TextStyle(fontSize: 11, height: 1.1, fontWeight: FontWeight.w500);
  static const _before = 3.0;

  /// [WordText.tail]에 넣을 이 표시와 그 폭. 댓글이 없으면 null.
  ({Widget child, double width})? tail(BuildContext context) {
    if (count <= 0) return null;
    final painter = TextPainter(
        text: TextSpan(
            text: '[$count]${_since > 0 ? '+$_since' : ''}',
            style: DefaultTextStyle.of(context).style.merge(_style)),
        textScaler: MediaQuery.textScalerOf(context),
        textDirection: Directionality.of(context))
      ..layout();
    final width =
        painter.width.ceilToDouble() + _before * (_since > 0 ? 2 : 1) + 1;
    painter.dispose();
    return (child: this, width: width);
  }

  @override
  Widget build(BuildContext context) {
    final style = _style.copyWith(
        color: faint
            ? faintColor(context)
            : Theme.of(context).colorScheme.primary);
    return Padding(
      padding: const EdgeInsets.only(left: _before, bottom: 6),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text('[$count]', semanticsLabel: '댓글 $count', style: style),
        if (_since > 0) ...[
          const SizedBox(width: _before),
          Text('+$_since', semanticsLabel: '새 댓글 $_since', style: style),
        ],
      ]),
    );
  }
}

/// 글 보기의 새 댓글 표시: 배경 없이 작은 빨간 글자를 위로 올림(웹의 "N"과 같은 모양).
class NewMark extends StatelessWidget {
  const NewMark(this.text, {super.key, required this.label});

  final String text;

  /// 읽어 주는 말.
  final String label;

  @override
  Widget build(BuildContext context) => Padding(
        // 가운데로 맞춘 줄에서 글자가 위쪽에 오게.
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text,
            semanticsLabel: label,
            style: const TextStyle(
                color: Color(0xFFE11D48),
                fontSize: 8,
                fontWeight: FontWeight.w700,
                height: 1)),
      );
}
