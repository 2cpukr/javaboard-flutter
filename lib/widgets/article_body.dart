import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'auth_image.dart';

/// 글 본문. 편집기로 쓴 글은 서식·사진·링크를 그대로, 일반 글은 글자로 보여 줍니다.
/// 첨부 사진은 게시판 설정에 따라 본문 위나 아래에 둡니다.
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
            child: AuthImage(image.imageUrl!, api: api, label: image.name),
          ),
    ];
    final html = article.html;
    final Widget text = html == null
        ? SelectableText(article.body, style: _bodyStyle(theme))
        : HtmlWidget(
            html,
            textStyle: _bodyStyle(theme),
            customWidgetBuilder: (element) {
              final src = element.attributes['src'];
              if (element.localName != 'img' || src == null) return null;
              return AuthImage(src, api: api, label: element.attributes['alt']);
            },
            onTapUrl: (url) => openLink(api, url),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!article.imagesBelow) ...images,
        text,
        if (article.imagesBelow) ...images,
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
