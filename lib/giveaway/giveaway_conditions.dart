import 'package:flutter/material.dart';

/// 신청 조건: 한 줄에 하나씩(웹 `fragments/giveaway`와 같음). 신청할 수 있는 회원에게는 오른쪽에 내 수와
/// 채웠는지(`met`)를 보이고, 비회원·글쓴이 등에게는 조건만 보입니다.
class GiveawayConditions extends StatelessWidget {
  const GiveawayConditions(this.checks, {super.key});

  final List<Map<String, dynamic>> checks;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final line = BorderSide(color: theme.colorScheme.outlineVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text('신청 조건', style: small?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        DecoratedBox(
          decoration: BoxDecoration(
              color: theme.colorScheme.surface,
              border: Border.fromBorderSide(line),
              borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            for (final (index, check) in checks.indexed)
              DecoratedBox(
                decoration: BoxDecoration(
                    border: index == 0 ? null : Border(top: line)),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  child: _row(theme, check),
                ),
              ),
          ]),
        ),
      ]),
    );
  }

  Widget _row(ThemeData theme, Map<String, dynamic> check) {
    final small = theme.textTheme.bodySmall;
    final met = check['met'] as bool?;
    final color = met == false ? theme.colorScheme.error : null;
    return MergeSemantics(
      child: Row(children: [
        SizedBox(width: 56, child: Text('${check['label']}', style: small)),
        Expanded(
          child: Text('${check['need']}',
              style: small?.copyWith(fontWeight: FontWeight.w600)),
        ),
        if (met != null) ...[
          Text('나는 ${check['mine']}',
              style: small?.copyWith(
                  color: color, fontWeight: met ? null : FontWeight.w600)),
          const SizedBox(width: 6),
          Icon(met ? Icons.check : Icons.close,
              size: 16,
              color: color ?? theme.colorScheme.primary,
              semanticLabel: met ? '채움' : '모자람'),
        ],
      ]),
    );
  }
}
