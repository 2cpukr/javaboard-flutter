import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';

/// 글과 함께 만들 것(투표, 나눔·사다리) 한 줄(제목 바로 아래, 웹 글쓰기와 같은 자리). 누르면 고치고 ×로 뺍니다.
class PartRow extends StatelessWidget {
  const PartRow(
      {super.key,
      required this.icon,
      required this.name,
      required this.title,
      required this.about,
      this.onChange,
      this.onRemove});

  final IconData icon;

  /// 무엇인지(투표, 나눔, 사다리).
  final String name;
  final String title;

  /// 오른쪽에 흐리게 보일 말(항목 수, 인원).
  final String about;
  final VoidCallback? onChange;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          hint: '$name 수정',
          child: InkWell(
            onTap: onChange,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(children: [
                Icon(icon, size: 20, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(title,
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text(about,
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: faintTextColor(context))),
              ]),
            ),
          ),
        ),
      ),
      IconButton(
          tooltip: '$name 빼기',
          icon: const Icon(Icons.close, size: 18),
          onPressed: onRemove),
      const SizedBox(width: 4),
    ]);
  }
}
