import 'package:flutter/material.dart';

import 'faint_color.dart';

/// 설명은 늘 보이게 두지 않고 흐린 물음표를 누르면 뜨는 작은 상자로 보입니다(사용자 결정 2026-12-27, 웹의
/// `pressNote`와 같음). 다른 곳을 누르면 닫힙니다.
class NoteButton extends StatelessWidget {
  const NoteButton({super.key, required this.about, required String this.note})
      : points = const [];

  /// 설명이 여러 가지면 하나에 한 줄씩, 앞에 점을 찍어 보입니다.
  const NoteButton.points(this.points, {super.key, required this.about})
      : note = null;

  /// 무엇의 설명인지(낭독기와 길게 누를 때).
  final String about;
  final String? note;
  final List<String> points;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      reservedPadding: const EdgeInsets.all(8),
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(theme.colorScheme.surface),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: theme.colorScheme.outlineVariant))),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(12)),
      ),
      menuChildren: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 296),
          child: Semantics(
              liveRegion: true,
              child: DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium,
                  child: note != null
                      ? Text(note!)
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: 4,
                          children: [
                              for (final point in points)
                                Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const ExcludeSemantics(child: Text('· ')),
                                      Expanded(child: Text(point)),
                                    ]),
                            ]))),
        ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: '$about 설명',
        icon: const Icon(Icons.help_outline, size: 20),
        color: menu.isOpen ? theme.colorScheme.primary : faintColor(context),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
