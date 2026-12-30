import 'package:flutter/material.dart';

/// 글과 그 아래 추첨 사이의 얇고 흐린 점선(웹의 `.giveaway-line`과 같음).
class GiveawayLine extends StatelessWidget {
  const GiveawayLine({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 14, bottom: 18),
        child: CustomPaint(
            size: const Size(double.infinity, 1),
            painter: _Dashes(Theme.of(context).colorScheme.outlineVariant)),
      );
}

class _Dashes extends CustomPainter {
  const _Dashes(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()..color = color;
    for (var x = 0.0; x < size.width; x += 6) {
      canvas.drawRect(
          Rect.fromLTRB(x, 0, (x + 3).clamp(0, size.width), 1), pen);
    }
  }

  @override
  bool shouldRepaint(_Dashes old) => old.color != color;
}
