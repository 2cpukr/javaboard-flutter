import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';
import 'feed_row.dart';

/// 질문에 건 포인트의 갈색(웹의 `.reward-box`와 같음).
Color rewardColor(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return Color.lerp(
      colors.onSurfaceVariant,
      colors.brightness == Brightness.dark
          ? const Color(0xFFFDE68A)
          : const Color(0xFF854D0E),
      0.55)!;
}

/// 글 목록에서 글쓴이 줄 오른쪽 끝의 작은 상자: 건 포인트("10P")나, [done]이면 회색 "채택됨".
class RewardMark extends StatelessWidget {
  const RewardMark(this.text, {super.key, this.done = false});

  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final small = ArticleTile.metaStyle(context);
    final color = done ? small?.color : rewardColor(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: done ? null : const Color(0xFFD9A441).withValues(alpha: 0.13),
        border: Border.all(color: color!.withValues(alpha: 0.38)),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
        child: Text(text,
            maxLines: 1,
            style: small?.copyWith(
                color: color, fontWeight: done ? null : FontWeight.w700)),
      ),
    );
  }
}

/// 글 보기의 제목 오른쪽 끝: "채택 되면 10P". 뒤에 [note]("2027-12-28까지"). 채택했거나 기간이 지났으면([done]) 흐리게.
class RewardLine extends StatelessWidget {
  const RewardLine(this.reward, {super.key, this.note, this.done = false});

  final String reward;
  final String? note;
  final bool done;

  @override
  Widget build(BuildContext context) => Text(
        [if (!done) '채택 되면', '${reward}P', if (note != null) note!].join(' '),
        style: ArticleTile.metaStyle(context)?.copyWith(
            color: done ? faintTextColor(context) : rewardColor(context)),
      );
}
