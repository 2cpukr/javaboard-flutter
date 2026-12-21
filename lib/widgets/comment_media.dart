import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'article_body.dart' show openLink;
import 'auth_image.dart';

/// 댓글의 사진: 작은 사진을 보이고, 누르면 큰 사진을 화면 가득 보여 줍니다.
class CommentPhoto extends StatelessWidget {
  const CommentPhoto({super.key, required this.api, required this.address});

  final ApiClient api;

  /// 댓글 사진 주소(/api/v1/boards/{code}/{글}/comment-images/{사진}).
  final String address;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 240, maxHeight: 240),
          child: InkWell(
            onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(
              builder: (_) => Scaffold(
                backgroundColor: Colors.black,
                appBar: AppBar(
                    backgroundColor: Colors.black,
                    foregroundColor: Colors.white),
                body: Center(
                  child: InteractiveViewer(
                      child: AuthImage(address, api: api, label: '댓글 사진')),
                ),
              ),
            )),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: AuthImage('$address?size=small', api: api, label: '댓글 사진'),
            ),
          ),
        ),
      ),
    );
  }
}

/// 댓글의 동영상: 누르면 댓글 안에서 그 사이트의 플레이어로 재생하고, 아래에 원래 주소 링크를 둡니다.
/// 누르기 전에는 플레이어를 불러오지 않습니다(다른 사이트에 아무것도 보내지 않음).
class CommentVideoView extends StatefulWidget {
  const CommentVideoView(
      {super.key, required this.api, required this.video, this.player});

  final ApiClient api;
  final CommentVideo video;

  /// 플레이어를 만듭니다(시험에서 바꿈). 없으면 웹뷰.
  final Widget Function(CommentVideo video)? player;

  @override
  State<CommentVideoView> createState() => _CommentVideoViewState();
}

class _CommentVideoViewState extends State<CommentVideoView> {
  bool _playing = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final video = widget.video;
    final width = video.vertical ? 200.0 : double.infinity;
    final box = AspectRatio(
      aspectRatio: video.vertical ? 9 / 16 : 16 / 9,
      child: _playing
          ? (widget.player ?? _webPlayer)(video)
          : Material(
              color: Colors.black,
              child: InkWell(
                onTap: () => setState(() => _playing = true),
                child: Center(
                  child: Icon(Icons.play_circle_fill,
                      size: 56, color: Colors.white, semanticLabel: '동영상 재생'),
                ),
              ),
            ),
    );
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Align(
        alignment: Alignment.centerLeft,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(borderRadius: BorderRadius.circular(6), child: box),
              TextButton.icon(
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  minimumSize: const Size(44, 32),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  textStyle: theme.textTheme.bodySmall,
                ),
                icon: const Icon(Icons.open_in_new, size: 14),
                label: Text(video.linkText),
                onPressed: () => openLink(widget.api, video.url),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 그 사이트의 플레이어를 웹뷰 안의 iframe으로 엽니다(사이트가 플레이어를 보이는 곳을 알도록 이 서버 주소에서).
  Widget _webPlayer(CommentVideo video) {
    final embed = Uri.tryParse(video.embedUrl);
    if (embed == null || embed.scheme != 'https') {
      return const ColoredBox(color: Colors.black);
    }
    final controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.black)
      ..setNavigationDelegate(NavigationDelegate(
        // 플레이어 안에서 누른 다른 주소는 바깥 브라우저로.
        onNavigationRequest: (request) {
          final uri = Uri.tryParse(request.url);
          if (request.isMainFrame &&
              uri != null &&
              uri.host.isNotEmpty &&
              uri.host != Uri.parse(widget.api.baseUrl).host) {
            openLink(widget.api, request.url);
            return NavigationDecision.prevent;
          }
          return NavigationDecision.navigate;
        },
      ))
      ..loadHtmlString(
          '<!doctype html><html><head><meta name="viewport" '
          'content="width=device-width,initial-scale=1"><style>'
          'html,body{margin:0;height:100%;background:#000}'
          'iframe{border:0;width:100%;height:100%}</style></head><body>'
          '<iframe src="${_attribute(embed.toString())}" '
          'allow="autoplay; encrypted-media; picture-in-picture; fullscreen" '
          'allowfullscreen></iframe></body></html>',
          baseUrl: widget.api.baseUrl);
    return WebViewWidget(controller: controller);
  }

  static String _attribute(String text) => text
      .replaceAll('&', '&amp;')
      .replaceAll('"', '&quot;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;');
}
