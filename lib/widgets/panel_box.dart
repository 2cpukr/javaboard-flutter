import 'package:flutter/material.dart';

import 'faint_color.dart';
import 'note_button.dart';

/// 글에 붙는 투표와 추첨(테두리 없음): 첫 줄에 [icon]·[title]과 오른쪽 끝의 [state], 그 아래 [children].
/// [quiet]이면 [title]은 보통 굵기, [state]는 작고 흐립니다.
/// 제목이 길면 [state]가 다음 줄로 내려갑니다. [note]는 [state] 뒤의 물음표를 누르면 뜹니다.
class PanelBox extends StatelessWidget {
  const PanelBox(
      {super.key,
      this.icon,
      this.quiet = false,
      required this.title,
      required this.state,
      this.spokenState,
      this.note = '',
      required this.children});

  final IconData? icon;
  final bool quiet;
  final String title;
  final String state;

  /// 낭독기가 [state] 대신 읽을 말(보이는 글이 숫자뿐일 때).
  final String? spokenState;
  final String note;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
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
                          style: quiet
                              ? theme.textTheme.bodyMedium
                              : theme.textTheme.titleSmall)),
                ]),
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Flexible(
                      child: Text(state,
                          semanticsLabel: spokenState,
                          style: quiet
                              ? theme.textTheme.bodySmall
                                  ?.copyWith(color: faintTextColor(context))
                              : theme.textTheme.labelMedium)),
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
