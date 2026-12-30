import 'dart:math';

import 'package:flutter/material.dart';

/// 답변의 "채택" 도장(웹의 `.qna-stamp`와 같음): 고를 수 있으면([onChoose]) 점선 동그라미, 채택한 답변에는 찍힌 도장.
class AnswerStamp extends StatelessWidget {
  const AnswerStamp({super.key, this.onChoose});

  final VoidCallback? onChoose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final choose = onChoose != null;
    final line = choose ? colors.primary : colors.onPrimary;
    final round = SizedBox.square(
      dimension: 34,
      child: CustomPaint(
        painter: _Ring(line, choose ? null : colors.primary),
        child: Center(
          // 동그라미 안의 그림이라 글자 크기 설정을 따르지 않습니다.
          child: Text('채택',
              textScaler: TextScaler.noScaling,
              style: TextStyle(
                  fontSize: 12,
                  height: 1,
                  fontWeight: FontWeight.w700,
                  color: line)),
        ),
      ),
    );
    if (!choose) {
      return Semantics(
          label: '채택된 답변',
          excludeSemantics: true,
          child: Transform.rotate(angle: -0.14, child: round));
    }
    return Semantics(
      button: true,
      label: '채택',
      excludeSemantics: true,
      onTap: onChoose,
      child: InkResponse(
          onTap: onChoose,
          radius: 24,
          child: Padding(padding: const EdgeInsets.all(7), child: round)),
    );
  }
}

class _Ring extends CustomPainter {
  const _Ring(this.line, this.fill);

  final Color line;

  /// 찍힌 도장의 바탕. 없으면 점선만.
  final Color? fill;

  static const _dashes = 18;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2;
    final pen = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = fill == null ? 1.5 : 1;
    if (fill case final color?) {
      canvas.drawCircle(center, radius, Paint()..color = color);
      canvas.drawCircle(center, radius - 2.5, pen);
      return;
    }
    const step = 2 * pi / _dashes;
    for (var i = 0; i < _dashes; i++) {
      canvas.drawArc(Rect.fromCircle(center: center, radius: radius - 1),
          i * step, step * 0.6, false, pen);
    }
  }

  @override
  bool shouldRepaint(_Ring old) => old.line != line || old.fill != fill;
}
