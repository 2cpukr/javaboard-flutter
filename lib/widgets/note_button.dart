import 'package:flutter/material.dart';

import '../board/read_mark.dart';

/// 설명은 늘 보이게 두지 않고 흐린 물음표를 누르면 뜨는 작은 상자로 보입니다(사용자 결정 2026-12-27, 웹의
/// `pressNote`와 같음). 다른 곳을 누르면 닫힙니다.
class NoteButton extends StatelessWidget {
  const NoteButton({super.key, required this.about, required this.note});

  /// 무엇의 설명인지(낭독기와 길게 누를 때).
  final String about;
  final String note;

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
              child: Text(note, style: theme.textTheme.bodyMedium)),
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
