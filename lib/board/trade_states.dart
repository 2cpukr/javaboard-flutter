import 'package:flutter/material.dart';

/// 중고장터 글의 거래 상태를 바꾸는 칸: 고를 수 있는 상태가 한 칸에 붙어 있고 지금 상태만 대표 색으로 채웁니다
/// (사용자 결정 2026-12-30, 웹과 같음). 다른 상태를 누르면 [onPick].
class TradeStates extends StatelessWidget {
  const TradeStates(
      {super.key,
      required this.labels,
      required this.current,
      required this.onPick});

  /// 상태의 값과 이름, 보이는 순서대로.
  final Map<String, String> labels;
  final String current;
  final void Function(String status) onPick;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final line = BorderSide(color: colors.outlineVariant);
    Widget cell(String status, {required bool first}) {
      final now = status == current;
      return Semantics(
        button: !now,
        selected: now,
        child: InkWell(
          onTap: now ? null : () => onPick(status),
          child: Container(
            constraints: const BoxConstraints(minHeight: 40),
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: now ? colors.primary : null,
                border: first ? null : Border(left: line)),
            child: Text(labels[status]!,
                maxLines: 1,
                style: theme.textTheme.bodyMedium?.copyWith(
                    color: now ? colors.onPrimary : colors.onSurfaceVariant,
                    fontWeight: now ? FontWeight.w600 : null)),
          ),
        ),
      );
    }

    // 폭이 좁거나 글자가 크면 칸 전체를 줄여 한 줄로 둡니다.
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Material(
        type: MaterialType.transparency,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(4), side: line),
        child: IntrinsicHeight(
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            for (final (i, status) in labels.keys.indexed)
              cell(status, first: i == 0),
          ]),
        ),
      ),
    );
  }
}
