import 'package:flutter/material.dart';

/// 추첨 위에 비스듬히 찍는 도장(웹과 같음, 사용자 결정 2026-12-30): 취소한 추첨의 회색 "취소", 내가 신청한 추첨의
/// 파란(앱 색) "신청 완료!".
class GiveawayStamp extends StatelessWidget {
  const GiveawayStamp.canceled({super.key, required this.size})
      : text = '취소',
        label = '취소된 추첨',
        spacing = .25;

  const GiveawayStamp.applied({super.key, required this.size})
      : text = '신청 완료!',
        label = '신청 완료',
        spacing = .06;

  final String text;
  final String label;

  /// 글자 사이(글자 크기의 몇 배).
  final double spacing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final color = text == '취소' ? colors.outline : colors.primary;
    final edge = Border.all(color: color, width: 1.5);
    return Transform.rotate(
      angle: -0.17,
      child: Semantics(
        label: label,
        excludeSemantics: true,
        child: Container(
          padding: const EdgeInsets.all(2),
          decoration: BoxDecoration(
              border: edge, borderRadius: BorderRadius.circular(8)),
          child: Container(
            padding:
                EdgeInsets.fromLTRB(size * .5, 0, size * (.5 - spacing), 0),
            decoration: BoxDecoration(
                border: edge, borderRadius: BorderRadius.circular(5)),
            child: Text(text,
                textScaler: TextScaler.noScaling,
                style: TextStyle(
                    color: color,
                    fontSize: size,
                    height: 1.3,
                    fontWeight: FontWeight.w800,
                    letterSpacing: size * spacing)),
          ),
        ),
      ),
    );
  }
}
