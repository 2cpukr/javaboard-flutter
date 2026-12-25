import 'package:flutter/material.dart';

/// 이름 뒤에 안 읽은 수가 붙는 탭(0이면 이름만).
class CountTab extends StatelessWidget {
  const CountTab(this.label, {super.key, this.count = 0});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Tab(
        child: SizedBox(
          width: double.infinity,
          // 글자를 크게 키운 폰에서는 이름을 자르지 않고, 들어갈 만큼만 줄입니다.
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(children: [
              Text(label),
              if (count > 0) ...[
                const SizedBox(width: 6),
                Badge(label: Text('$count')),
              ],
            ]),
          ),
        ),
      );
}
