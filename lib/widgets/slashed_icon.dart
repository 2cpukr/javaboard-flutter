import 'package:flutter/material.dart';

/// 빗금을 그은 아이콘(감춤): Material에 "…_off"가 없는 아이콘에 씁니다. 색과 크기는 [Icon]처럼 둘레를 따릅니다.
class SlashedIcon extends StatelessWidget {
  const SlashedIcon(this.icon, {super.key});

  final IconData icon;

  @override
  Widget build(BuildContext context) => CustomPaint(
      foregroundPainter: _Slash(
          IconTheme.of(context).color!,
          AppBarTheme.of(context).backgroundColor ??
              Theme.of(context).colorScheme.surface),
      child: Icon(icon));
}

/// 왼쪽 위에서 오른쪽 아래로 긋는 선. 아이콘과 붙어 보이지 않게 옆에 바탕색 틈을 둡니다.
class _Slash extends CustomPainter {
  const _Slash(this.color, this.paper);

  final Color color;
  final Color paper;

  @override
  void paint(Canvas canvas, Size size) {
    final unit = size.width / 24;
    final line = Paint()..strokeWidth = 2 * unit;
    final from = Offset(3, 3) * unit;
    final to = Offset(21, 21) * unit;
    final gap = Offset(1.4, -1.4) * unit;
    canvas.drawLine(from + gap, to + gap, line..color = paper);
    canvas.drawLine(from, to, line..color = color);
  }

  @override
  bool shouldRepaint(_Slash old) => old.color != color || old.paper != paper;
}
