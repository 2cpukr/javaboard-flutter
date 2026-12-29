import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';

/// 글과 함께 만들 투표 한 줄(제목 바로 아래, 웹 글쓰기와 같은 자리). 누르면 고치고 ×로 뺍니다.
class PollRow extends StatelessWidget {
  const PollRow(this.poll, {super.key, this.onChange, this.onRemove});

  /// 투표 넣기 화면의 값(`title`, `options` …).
  final Map<String, dynamic> poll;
  final VoidCallback? onChange;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Row(children: [
      Expanded(
        child: Semantics(
          button: true,
          hint: '투표 고치기',
          child: InkWell(
            onTap: onChange,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
              child: Row(children: [
                Icon(Icons.poll_outlined,
                    size: 20, color: theme.colorScheme.onSurfaceVariant),
                const SizedBox(width: 8),
                Expanded(
                    child: Text('${poll['title']}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
                const SizedBox(width: 8),
                Text('항목 ${(poll['options'] as List).length}개',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: faintTextColor(context))),
              ]),
            ),
          ),
        ),
      ),
      IconButton(
          tooltip: '투표 빼기',
          icon: const Icon(Icons.close, size: 18),
          onPressed: onRemove),
      const SizedBox(width: 4),
    ]);
  }
}
