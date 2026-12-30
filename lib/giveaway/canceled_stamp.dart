import 'package:flutter/material.dart';

/// 취소한 추첨 위에 비스듬히 찍는 회색 "취소" 도장(웹의 `canceled-stamp`와 같음, 사용자 결정 2026-12-30).
class CanceledStamp extends StatelessWidget {
  const CanceledStamp({super.key, required this.size});

  final double size;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.outline;
    final edge = Border.all(color: color, width: 1.5);
    return Transform.rotate(
      angle: -0.17,
      child: Semantics(
        label: '취소된 추첨',
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
              border: edge, borderRadius: BorderRadius.circular(8)),
          child: Container(
            padding: EdgeInsets.fromLTRB(size * .5, 0, size * .25, 0),
            decoration: BoxDecoration(
                border: edge, borderRadius: BorderRadius.circular(5)),
            child: Text('취소',
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    color: color,
                    fontSize: size,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    letterSpacing: size * .25)),
          ),
        ),
      ),
    );
  }
}
