import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'auth_image.dart';
import 'linked_text.dart';
import 'rich_body.dart';

/// 글 본문. 편집기로 쓴 글은 서식·사진·링크를 그대로, 일반 글은 글자로(주소는 링크로) 보여 줍니다.
/// 길게 눌러 글자를 복사할 수 있고, 첨부 사진은 게시판 설정에 따라 본문 위나 아래에 둡니다.
class ArticleBody extends StatelessWidget {
  const ArticleBody({super.key, required this.article, required this.api});

  /// 본문 글자: 16에 줄 간격을 넉넉히(긴 글을 편하게 읽게).
  static TextStyle? _bodyStyle(ThemeData theme) =>
      theme.textTheme.bodyLarge?.copyWith(height: 1.65);

  final ArticleDetail article;
  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final images = [
      for (final image in article.images)
        if (image.imageUrl != null)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
              TapPhoto(image.imageUrl!, api: api, label: image.name),
              if (image.originalUrl != null)
                TextButton.icon(
                    onPressed: () =>
                        showPhoto(context, api, image.originalUrl!, image.name),
                    icon: const Icon(Icons.zoom_in),
                    label: const Text('원본 보기')),
            ]),
          ),
    ];
    final html = article.html;
    final text = SelectionArea(
        child: html == null
            ? LinkedText(linkParts(article.body), style: _bodyStyle(theme))
            : RichBody(html, api: api, style: _bodyStyle(theme)));
    final notice = article.notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null && notice.top) ...[
          _PostNotice(notice),
          const SizedBox(height: 16),
        ],
        if (!article.imagesBelow) ...images,
        text,
        if (article.imagesBelow) ...images,
        if (notice != null && notice.bottom) ...[
          const SizedBox(height: 16),
          _PostNotice(notice),
        ],
      ],
    );
  }
}

/// 관리자가 이 게시판의 글마다 붙인 안내문.
class _PostNotice extends StatelessWidget {
  const _PostNotice(this.notice);

  final PostNotice notice;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      container: true,
      label: '게시판 안내',
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: colors.surfaceContainerLow,
          border: Border.all(color: colors.outlineVariant),
          borderRadius: BorderRadius.circular(8),
        ),
        child: LinkedText(notice.parts,
            style: theme.textTheme.bodyMedium
                ?.copyWith(height: 1.5, color: colors.onSurfaceVariant)),
      ),
    );
  }
}

/// 링크를 바깥 브라우저로 엽니다. http(s) 주소만 열고(사이트 안 주소는 서버 주소를 붙임),
/// 그 밖의 주소(javascript: 등)는 열지 않습니다.
Future<bool> openLink(ApiClient api, String url) async {
  final full = url.startsWith('/') ? api.resolve(url) : url;
  final uri = Uri.tryParse(full);
  if (uri == null || (uri.scheme != 'http' && uri.scheme != 'https')) {
    return true;
  }
  return launchUrl(uri, mode: LaunchMode.externalApplication);
}
