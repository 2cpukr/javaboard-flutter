import 'package:flutter/material.dart';

/// 순위의 등수: 1~3등은 금·은·동 바탕(웹의 `.place-mark`와 같은 색), 그 뒤는 흐린 숫자.
class PlaceMark extends StatelessWidget {
  const PlaceMark(this.rank, {super.key, this.round = false});

  final int rank;

  /// 그림 구석에 붙는 동그란 모양(회원순위 1위).
  final bool round;

  static const _medals = [
    (Color(0xFFF0D58C), Color(0xFF5A4206)),
    (Color(0xFFCFD7E3), Color(0xFF33405A)),
    (Color(0xFFE6C1A3), Color(0xFF5E3212)),
  ];

  static bool medal(int rank) => rank >= 1 && rank <= _medals.length;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (back, ink) =
        medal(rank) ? _medals[rank - 1] : (null, colors.onSurfaceVariant);
    return Container(
      constraints: BoxConstraints(minWidth: round ? 20 : 28),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
      decoration: BoxDecoration(
        color: back,
        borderRadius: BorderRadius.circular(round ? 10 : 2),
        boxShadow:
            round ? [BoxShadow(color: colors.surface, spreadRadius: 2)] : null,
      ),
      child: Text('$rank',
          textAlign: TextAlign.center,
          style: TextStyle(
              fontSize: round ? 12 : 14,
              height: round ? 1.3 : 1.35,
              color: ink,
              fontWeight: medal(rank) ? FontWeight.w700 : null)),
    );
  }
}
