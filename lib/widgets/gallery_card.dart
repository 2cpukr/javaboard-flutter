import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'auth_image.dart';
import 'feed_row.dart';

/// 갤러리 게시판의 글 하나: 첫 사진(없으면 빈 그림), 제목, 글쓴이와 날짜.
class GalleryCard extends StatelessWidget {
  const GalleryCard(
      {super.key,
      required this.row,
      required this.api,
      required this.onTap,
      this.category});

  final ArticleRow row;
  final ApiClient api;
  final VoidCallback onTap;

  /// 제목 앞의 분류 이름.
  final String? category;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final small = ArticleTile.metaStyle(context);
    final picture = row.picture;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AspectRatio(
          aspectRatio: 4 / 3,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: picture == null
                ? ColoredBox(
                    color: colors.surfaceContainerHigh,
                    child: Icon(Icons.image_outlined,
                        size: 36, color: colors.outline),
                  )
                : AuthImage('$picture?size=small', api: api, cover: true),
          ),
        ),
        const SizedBox(height: 6),
        Row(children: [
          if (row.secret)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(Icons.lock_outline,
                  size: 15, semanticLabel: '비밀글', color: small?.color),
            ),
          if (category != null) CategoryMark(category!),
          Expanded(
            child: Text(row.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.bodyLarge),
          ),
          if (row.comments > 0)
            Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Text('${row.comments}',
                  semanticsLabel: '댓글 ${row.comments}',
                  style: theme.textTheme.bodyMedium
                      ?.copyWith(color: colors.primary)),
            ),
        ]),
        Text('${row.author.name}  ${row.date}',
            maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
      ]),
    );
  }
}
