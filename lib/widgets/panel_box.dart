import 'package:flutter/material.dart';

import 'faint_color.dart';
import 'note_button.dart';

/// 글에 붙는 상자(투표, 나눔): 첫 줄에 [icon]·[title]과 오른쪽 끝의 [state], 그 아래 [children].
/// [framed]가 아니면 테두리 없이 아래에 선 하나만 긋고, [title]은 보통 굵기, [state]는 작고 흐립니다.
/// 제목이 길면 [state]가 다음 줄로 내려갑니다. [note]는 [state] 뒤의 물음표를 누르면 뜹니다.
class PanelBox extends StatelessWidget {
  const PanelBox(
      {super.key,
      this.icon,
      this.framed = true,
      required this.title,
      required this.state,
      this.spokenState,
      this.note = '',
      required this.children});

  final IconData? icon;
  final bool framed;
  final String title;
  final String state;

  /// 낭독기가 [state] 대신 읽을 말(보이는 글이 숫자뿐일 때).
  final String? spokenState;
  final String note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final line = theme.colorScheme.outlineVariant;
    return Container(
      padding:
          framed ? const EdgeInsets.all(12) : const EdgeInsets.only(bottom: 16),
      decoration: framed
          ? BoxDecoration(
              border: Border.all(color: line),
              borderRadius: BorderRadius.circular(8),
            )
          : BoxDecoration(border: Border(bottom: BorderSide(color: line))),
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
                  if (icon != null) ...[
                    Icon(icon, size: 20),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                      child: Text(title,
                          style: framed
                              ? theme.textTheme.titleSmall
                              : theme.textTheme.bodyMedium)),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(state,
                          semanticsLabel: spokenState,
                          style: framed
                              ? theme.textTheme.labelMedium
                              : theme.textTheme.bodySmall
                                  ?.copyWith(color: faintTextColor(context)))),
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
