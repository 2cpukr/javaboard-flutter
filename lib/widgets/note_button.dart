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
  Widget build(BuildContext context) => PressBox(
        icon: Icons.help_outline,
        tooltip: '$about 설명',
        child: note != null
            ? Text(note!)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                    for (final point in points)
                      Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const ExcludeSemantics(child: Text('· ')),
                            Expanded(child: Text(point)),
                          ]),
                  ]),
      );
}

/// 흐린 아이콘을 누르면 [child]가 뜨는 작은 상자. 다른 곳을 누르면 닫힙니다.
class PressBox extends StatelessWidget {
  const PressBox(
      {super.key,
      required this.icon,
      required this.tooltip,
      required this.child,
      this.onOpen,
      this.atEnd = false});

  final IconData icon;
  final String tooltip;
  final Widget child;

  /// 열 때마다(그때 불러올 것이 있으면).
  final VoidCallback? onOpen;

  /// 아이콘이 줄의 오른쪽 끝에 있으면 상자를 가장 넓게 두고 오른쪽 끝을 아이콘에 맞춥니다.
  final bool atEnd;

  static const _width = 296.0, _padding = 12.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MenuAnchor(
      onOpen: onOpen,
      alignmentOffset:
          atEnd ? const Offset(-_width - 2 * _padding, 0) : Offset.zero,
      reservedPadding: const EdgeInsets.all(8),
      style: MenuStyle(
        alignment: atEnd ? AlignmentDirectional.bottomEnd : null,
        backgroundColor: WidgetStatePropertyAll(theme.colorScheme.surface),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8),
            side: BorderSide(color: theme.colorScheme.outlineVariant))),
        padding: const WidgetStatePropertyAll(EdgeInsets.all(_padding)),
      ),
      menuChildren: [
        ConstrainedBox(
          constraints:
              BoxConstraints(minWidth: atEnd ? _width : 0, maxWidth: _width),
          child: Semantics(
              liveRegion: true,
              child: DefaultTextStyle.merge(
                  style: theme.textTheme.bodyMedium, child: child)),
        ),
      ],
      builder: (context, menu, _) => IconButton(
        tooltip: tooltip,
        icon: Icon(icon, size: 20),
        color: menu.isOpen ? theme.colorScheme.primary : faintColor(context),
        onPressed: () => menu.isOpen ? menu.close() : menu.open(),
      ),
    );
  }
}
