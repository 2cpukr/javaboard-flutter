import 'package:flutter/material.dart';

/// 이름 뒤에 안 읽은 수가 붙는 탭(0이면 이름만).
class CountTab extends StatelessWidget {
  const CountTab(this.label, {super.key, this.count = 0});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Tab(
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Flexible(
            child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          if (count > 0) ...[
            const SizedBox(width: 6),
            Badge(label: Text('$count')),
          ],
        ]),
      );
}
