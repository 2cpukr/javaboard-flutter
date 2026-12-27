import 'package:flutter/material.dart';

/// 글 아래에 붙는 테두리 상자(투표, 나눔): 첫 줄에 [icon]·[title]과 오른쪽 끝의 [state], 그 아래 [children].
class PanelBox extends StatelessWidget {
  const PanelBox(
      {super.key,
      required this.icon,
      required this.title,
      required this.state,
      required this.children});

  final IconData icon;
  final String title;
  final String state;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, size: 20),
            const SizedBox(width: 6),
            Expanded(child: Text(title, style: theme.textTheme.titleSmall)),
            Text(state, style: theme.textTheme.labelMedium),
          ]),
          ...children,
        ],
      ),
    );
  }
}
