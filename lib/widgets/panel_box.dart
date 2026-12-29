import 'package:flutter/material.dart';

import 'note_button.dart';

/// 글에 붙는 테두리 상자(투표, 나눔): 첫 줄에 [icon]·[title]과 오른쪽 끝의 [state], 그 아래 [children].
/// 제목이 길면 [state]가 다음 줄로 내려갑니다. [note]는 [state] 뒤의 물음표를 누르면 뜹니다.
class PanelBox extends StatelessWidget {
  const PanelBox(
      {super.key,
      required this.icon,
      required this.title,
      required this.state,
      this.note = '',
      required this.children});

  final IconData icon;
  final String title;
  final String state;
  final String note;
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
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              children: [
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 20),
                  const SizedBox(width: 6),
                  Flexible(
                      child: Text(title, style: theme.textTheme.titleSmall)),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(state, style: theme.textTheme.labelMedium)),
                  if (note.isNotEmpty) NoteButton(about: title, note: note),
                ]),
              ],
            ),
          ),
          ...children,
        ],
      ),
    );
  }
}
