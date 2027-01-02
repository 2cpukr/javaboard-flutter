import 'package:flutter/material.dart';

import '../api/api_client.dart';
import 'giveaway_member.dart';

/// 랜덤 추첨의 당첨자: 위의 표들과 같은 테두리에 한 줄에 둘씩(웹 `fragments/giveaway`와 같음). 스무 명까지 보이고
/// 나머지는 눌러서 봅니다.
class WinnerTable extends StatefulWidget {
  const WinnerTable(this.winners,
      {super.key, required this.api, this.besideIcon = false});

  static const _shown = 20;

  /// 당첨자(`name`, `icon`).
  final List<Map<String, dynamic>> winners;
  final ApiClient api;
  final bool besideIcon;

  @override
  State<WinnerTable> createState() => _WinnerTableState();
}

class _WinnerTableState extends State<WinnerTable> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final line = BorderSide(color: theme.colorScheme.outlineVariant);
    final winners = widget.winners;
    final others = winners.length - WinnerTable._shown;
    final shown = _all || others <= 0 ? winners.length : WinnerTable._shown;
    final perLine = winners.length > 1 ? 2 : 1;
    Widget cell(int index) => Container(
          constraints: const BoxConstraints(minHeight: 30),
          alignment: Alignment.centerLeft,
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: index < shown
              ? GiveawayMember(winners[index],
                  api: widget.api, besideIcon: widget.besideIcon, style: small)
              : null,
        );
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('당첨자', style: small?.copyWith(fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        Table(
          border: TableBorder(
              top: line,
              bottom: line,
              left: line,
              right: line,
              horizontalInside: line,
              verticalInside: line,
              borderRadius: BorderRadius.circular(8)),
          children: [
            for (var row = 0; row < shown; row += perLine)
              TableRow(children: [
                for (var i = row; i < row + perLine; i++) cell(i),
              ]),
          ],
        ),
        if (shown < winners.length)
          Center(
            child: TextButton(
                onPressed: () => setState(() => _all = true),
                child: Text('나머지 $others명 보기')),
          ),
      ]),
    );
  }
}
