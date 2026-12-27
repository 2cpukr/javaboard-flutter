import 'package:flutter/material.dart';

import '../widgets/linked_text.dart';
import 'article_models.dart';
import 'feed_row.dart';

/// 질문 아래에 한 번 더 보이는 채택된 답변. 댓글은 제자리에 그대로 있습니다(사용자 결정 2026-12-27).
class ChosenAnswer extends StatelessWidget {
  const ChosenAnswer(this.comment, {super.key, required this.onFind});

  final Comment comment;
  final VoidCallback onFind;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = ArticleTile.metaStyle(context);
    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.fromLTRB(12, 0, 4, 12),
      decoration: BoxDecoration(
        border: Border.all(color: theme.colorScheme.outlineVariant),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Text('채택된 답변',
              style: small?.copyWith(
                  color: theme.colorScheme.primary,
                  fontWeight: FontWeight.w600)),
          const SizedBox(width: 8),
          Expanded(
              child: Text(comment.author.name,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: small)),
          TextButton(onPressed: onFind, child: Text('댓글에서 보기', style: small)),
        ]),
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: SelectionArea(
            child: LinkedText(linkParts(comment.content),
                style: theme.textTheme.bodyLarge
                    ?.copyWith(fontSize: 15, height: 1.5)),
          ),
        ),
      ]),
    );
  }
}
