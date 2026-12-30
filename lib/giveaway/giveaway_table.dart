import 'package:flutter/material.dart';

/// 추첨의 내용(마감·신청·포인트)이나 신청 조건을 한 줄에 하나씩(웹 `fragments/giveaway`와 같음): 이름 `label`,
/// 값 `need`. 신청할 수 있는 회원에게는 조건 오른쪽에 내 수와 채웠는지(`met`)도 보입니다.
class GiveawayTable extends StatelessWidget {
  const GiveawayTable(this.rows, {super.key, this.title});

  final String? title;
  final List<Map<String, dynamic>> rows;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final line = BorderSide(color: theme.colorScheme.outlineVariant);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      // 상자가 넓어도 표는 내용만큼만.
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (title != null) ...[
          Text(title!, style: small?.copyWith(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
        ],
        IntrinsicWidth(
            child: DecoratedBox(
          decoration: BoxDecoration(
              border: Border.fromBorderSide(line),
              borderRadius: BorderRadius.circular(8)),
          child: Column(children: [
            for (final (index, check) in rows.indexed)
              DecoratedBox(
                decoration: BoxDecoration(
                    border: index == 0 ? null : Border(top: line)),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  child: _row(theme, check),
                ),
              ),
          ]),
        )),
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
          const SizedBox(width: 20),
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
