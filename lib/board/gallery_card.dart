import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import 'article_models.dart';
import 'feed_row.dart';
import 'read_posts.dart';

/// 갤러리 게시판의 글 하나: 첫 사진(없으면 빈 그림), 제목(두 줄까지), 글쓴이와 날짜.
class GalleryCard extends StatelessWidget {
  const GalleryCard(
      {super.key,
      required this.row,
      required this.api,
      required this.onTap,
      this.category,
      this.read});

  final ArticleRow row;
  final ApiClient api;
  final VoidCallback onTap;

  /// 제목 앞의 분류 이름.
  final String? category;

  /// 읽은 글이면 그 기록.
  final ReadPost? read;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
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
        // 제목이 한 줄이어도 카드 높이가 같게.
        SizedBox(
          height: (PostHeading.lineHeight(context) * 2 +
                  MediaQuery.textScalerOf(context).scale(12) * 1.5)
              .ceilToDouble(),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            PostHeading(row.title,
                comments: row.comments,
                read: read,
                secret: row.secret,
                confirmedAd: row.confirmedAd,
                category: category),
            Flexible(
              child: Text('${row.author.name}  ${row.date}',
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: small),
            ),
          ]),
        ),
      ]),
    );
  }
}
