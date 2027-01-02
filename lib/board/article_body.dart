import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import 'article_models.dart';
import 'link_summary.dart';
import 'post_notice.dart';
import 'rich_body.dart';

/// 글 본문. 편집기로 쓴 글은 서식·사진·링크를 그대로, 일반 글은 글자로(주소는 링크로) 보여 줍니다.
/// 길게 눌러 글자를 복사할 수 있고, 첨부 사진은 게시판 설정에 따라 본문 위나 아래에 둡니다.
class ArticleBody extends StatelessWidget {
  const ArticleBody(
      {super.key,
      required this.article,
      required this.api,
      this.onRemoveSummary,
      this.onOpenLink});

  /// 본문 글자: 16에 줄 간격을 넉넉히(긴 글을 편하게 읽게).
  static TextStyle? _bodyStyle(ThemeData theme) =>
      theme.textTheme.bodyLarge?.copyWith(height: 1.65);

  final ArticleDetail article;
  final ApiClient api;

  /// 내 글의 링크 요약을 지웁니다.
  final void Function(LinkSummary summary)? onRemoveSummary;

  /// 해외 링크의 요약을 처음 펼 때 자세한 내용을 묻습니다.
  final OpenLinkDetail? onOpenLink;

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
              TapPhoto(image.imageUrl!,
                  api: api, label: image.name, size: image.shownSize),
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
    final summaries = LinkSummaries(article.links,
        onOpen: onOpenLink, onRemove: article.mine ? onRemoveSummary : null);
    final text = SelectionArea(
        child: html == null
            ? TextWithSummaries(article.body,
                summaries: summaries, style: _bodyStyle(theme))
            : RichBody(html,
                api: api, summaries: summaries, style: _bodyStyle(theme)));
    final notice = article.notice;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (notice != null && notice.top) ...[
          PostNoticeBox(notice, api: api),
          const SizedBox(height: 16),
        ],
        if (!article.imagesBelow) ...images,
        text,
        if (article.imagesBelow) ...images,
        if (notice != null && notice.bottom) ...[
          const SizedBox(height: 16),
          PostNoticeBox(notice, api: api),
        ],
      ],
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
