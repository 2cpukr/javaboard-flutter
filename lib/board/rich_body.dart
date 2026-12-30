import 'package:flutter/material.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:html/dom.dart' as dom;

import '../api/api_client.dart';
import '../photo/auth_image.dart';
import '../widgets/linked_text.dart';
import 'article_body.dart' show openLink;
import 'article_models.dart';
import 'code_block.dart';
import 'comment_media.dart';
import 'link_summary.dart';

/// 글쓴이가 정한 크기와 자리의 사진: 글 폭의 몇 %인지(`rich-size-40`)와 가운데·오른쪽
/// (`text-align-center`)이 클래스로 옵니다(웹의 `rich.css`). 원래 크기보다 키우지 않고,
/// 정하지 않은 사진은 그대로 둡니다.
class SizedPhoto extends StatelessWidget {
  const SizedPhoto(this.classes, {super.key, required this.child});

  final Iterable<String> classes;
  final Widget child;

  static final _size = RegExp(r'^rich-size-([2-9][05])$');

  @override
  Widget build(BuildContext context) {
    final percent =
        classes.map((name) => _size.firstMatch(name)?.group(1)).nonNulls;
    final sized = percent.isEmpty
        ? child
        : FractionallySizedBox(
            alignment: Alignment.topLeft,
            widthFactor: int.parse(percent.first) / 100,
            child: Align(
                alignment: Alignment.topLeft, heightFactor: 1, child: child),
          );
    final place = classes.contains('text-align-center')
        ? Alignment.topCenter
        : classes.contains('text-align-right')
            ? Alignment.topRight
            : null;
    if (place == null) return sized;
    return Align(alignment: place, heightFactor: 1, child: sized);
  }
}

/// 웹 편집기로 쓴 글의 본문. 웹의 `rich.css`와 같은 모양으로 보입니다: 글자색, 정렬, 줄 간격,
/// 띄어 쓴 칸, 표 테두리, 할 일 목록, 인용, 코드, 유튜브·틱톡 동영상(누르면 재생).
class RichBody extends StatelessWidget {
  const RichBody(this.html,
      {super.key,
      required this.api,
      this.summaries = LinkSummaries.none,
      this.style});

  final String html;
  final ApiClient api;
  final LinkSummaries summaries;
  final TextStyle? style;

  /// 편집기 글자색의 클래스(서버 `EditorColor`)와 웹에서 보이는 색.
  static const _colors = {
    'text-color-red': '#dc2626',
    'text-color-orange': '#ea580c',
    'text-color-green': '#16a34a',
    'text-color-blue': '#2563eb',
    'text-color-purple': '#9333ea',
    'text-color-gray': '#6b7280',
  };
  static const _alignClass = 'text-align-';
  static const _row = 'rich-row';
  static final _shape = RegExp(r'^rich-shape-(\d{1,2})$');

  static const _packed = {'td', 'th', 'li', 'blockquote'};
  static const _lines = {'p', 'h2', 'h3', 'summary'};
  static final _spaces = RegExp(r'\s{2}|\t');
  static final _blankLine = RegExp(r'<p(\s[^>]*)?></p>');

  static final _youtube =
      RegExp(r'^https://www\.youtube(?:-nocookie)?\.com/embed/([\w-]+)');
  // 되풀이 재생(loop=1)이 붙은 주소도, 옛 서버의 붙지 않은 주소도.
  static final _tiktok =
      RegExp(r'^https://www\.tiktok\.com/player/v1/(\d+)(?:\?loop=1)?$');

  static String _css(Color color) =>
      '#${(color.toARGB32() & 0xffffff).toRadixString(16).padLeft(6, '0')}';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final line = _css(colors.outlineVariant);
    final soft = _css(colors.surfaceContainerHigh);
    return HtmlWidget(
      // 편집기에서 막 쓴 것은 빈 줄이 빈 문단입니다(글 화면의 것에는 줄바꿈이 들어 있음).
      html.replaceAllMapped(
          _blankLine, (match) => '<p${match[1] ?? ''}><br></p>'),
      textStyle: style,
      customStylesBuilder: (element) => {
        ...?switch (element.localName) {
          'table' => {
              'border': '1px solid $line',
              'border-collapse': 'collapse',
              'width': '100%',
            },
          'td' => {
              'border': '1px solid $line',
              'padding': '7px 10px',
              'vertical-align': 'top',
            },
          'th' => {
              'border': '1px solid $line',
              'padding': '7px 10px',
              'vertical-align': 'top',
              'text-align': 'left',
              'background-color': soft,
            },
          'blockquote' => {
              'border-left': '4px solid $line',
              'margin': '0 0 1em 0',
              'padding-left': '16px',
              'color': _css(colors.onSurfaceVariant),
            },
          // 칸과 목록 안에서는 앞뒤를 띄우지 않습니다(편집기는 칸마다 문단을 넣음).
          'p' when _packed.contains(element.parent?.localName) => {
              'margin': '0'
            },
          // Enter를 친 다음 줄은 바로 아래에 붙고, 빈 줄이 문단을 나눕니다.
          'p' => {
              if (element.previousElementSibling?.localName == 'p')
                'margin-top': '0',
              if (element.nextElementSibling?.localName == 'p')
                'margin-bottom': '0',
            },
          'code' => {'background-color': soft},
          // 사이는 웹처럼 조금만.
          'pre' || 'figure' => {'margin': '0.75em 0'},
          _ => null,
        },
        // 띄어 쓴 칸 여러 개는 그대로(로그나 표처럼 맞춰 쓴 줄). 여기의 pre도 긴 줄은 꺾입니다.
        if (_lines.contains(element.localName) &&
            _spaces.hasMatch(element.text))
          'white-space': 'pre',
        if (element.classes.contains('rich-table')) 'margin': '1em 0',
        if (element.classes.contains(_row)) 'margin': '0.75em 0',
        // 글 화면(rich-tasks)과 편집기에서 막 쓴 것(data-type)은 표시가 다릅니다.
        if (element.classes.contains('rich-tasks') ||
            element.attributes['data-type'] == 'taskList') ...{
          'list-style-type': 'none',
          'padding-left': '4px',
        },
        for (final name in element.classes)
          if (name.startsWith(_alignClass))
            'text-align': name.substring(_alignClass.length)
          else if (_colors[name] case final color?)
            'color': color,
      },
      customWidgetBuilder: (element) {
        final src = element.attributes['src'];
        switch (element.localName) {
          case 'div' when element.classes.contains(_row):
            return _sideBySide(context, element.children);
          case 'a':
            return _address(element);
          case 'pre':
            return CodeBlock(element.text, style: style);
          case 'img' when src != null:
            return SizedPhoto(element.classes,
                child: TapPhoto(src,
                    api: api,
                    label: element.attributes['alt'] ?? '',
                    size: _sizeOf(element)));
          case 'figure' when element.querySelector('img[src]') != null:
            return SizedPhoto(element.classes,
                child: _figure(context, element));
          case 'iframe' when src != null:
            if (_tiktok.firstMatch(src)?.group(1) case final id?) {
              return CommentVideoView(
                  api: api,
                  video: CommentVideo(
                      url: 'https://www.tiktok.com/@/video/$id',
                      embedUrl: src,
                      linkText: '틱톡에서 보기',
                      vertical: true));
            }
            final id = _youtube.firstMatch(src)?.group(1);
            if (id == null) return const SizedBox.shrink();
            return CommentVideoView(
                api: api,
                video: CommentVideo(
                    url: 'https://www.youtube.com/watch?v=$id',
                    embedUrl: src,
                    linkText: '유튜브에서 보기'));
          case 'li'
              when element.classes.contains('rich-task') ||
                  element.attributes['data-type'] == 'taskItem':
            return _task(
                context,
                element.classes.contains('done') ||
                    element.attributes['data-checked'] == 'true',
                element.children
                    .where((child) => child.localName == 'div')
                    .map((child) => child.innerHtml)
                    .join());
        }
        return null;
      },
      onTapUrl: (url) => openLink(api, url),
    );
  }

  /// 글자가 주소 그대로인 링크: 한 줄에 홀로 있고 요약이 있으면 아래에 요약을, 길면 한 줄로 줄여서.
  Widget? _address(dom.Element link) {
    final href = link.attributes['href'];
    if (href == null || link.text.trim() != href) return null;
    if (summaries.of(href) case final summary? when _alone(link)) {
      return LinkWithSummary(summary,
          style: style,
          onOpen: summaries.onOpen,
          onRemove: summaries.onRemove == null
              ? null
              : () => summaries.onRemove!(summary));
    }
    return href.length <= longAddress
        ? null
        : InlineCustomWidget(
            alignment: PlaceholderAlignment.baseline,
            baseline: TextBaseline.alphabetic,
            child: LongAddress(href,
                style: style, onTap: () => openLink(api, href)));
  }

  /// 문단의 그 줄에 링크만 있는지.
  static bool _alone(dom.Element link) {
    final line = link.parent;
    if (line?.localName != 'p') return false;
    final at = line!.nodes.indexOf(link);
    bool edge(int i) =>
        i < 0 ||
        i >= line.nodes.length ||
        line.nodes[i] is dom.Element &&
            (line.nodes[i] as dom.Element).localName == 'br';
    return edge(at - 1) && edge(at + 1);
  }

  /// 글에 적힌 사진 크기. 없으면 null.
  static Size? _sizeOf(dom.Element image) => photoSize(
      num.tryParse(image.attributes['width'] ?? ''),
      num.tryParse(image.attributes['height'] ?? ''));

  /// 사진과 그 아래의 설명. [shape]이면 나란히 놓인 것으로, 폭이 높이의 그만큼인 자리를 채웁니다.
  Widget _figure(BuildContext context, dom.Element element, {double? shape}) {
    final image = element.localName == 'img'
        ? element
        : element.querySelector('img[src]')!;
    final caption = element.querySelector('figcaption')?.text ?? '';
    final photo = TapPhoto(image.attributes['src']!,
        api: api,
        label: image.attributes['alt'] ?? '',
        cover: shape != null,
        size: shape == null ? _sizeOf(image) : null);
    return Column(mainAxisSize: MainAxisSize.min, children: [
      if (shape == null)
        photo
      else
        AspectRatio(
            aspectRatio: shape,
            child: ClipRRect(
                borderRadius: BorderRadius.circular(8), child: photo)),
      if (caption.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(caption,
              textAlign: TextAlign.center,
              style: (style ?? const TextStyle()).copyWith(
                  color: Theme.of(context).colorScheme.onSurfaceVariant)),
        ),
    ]);
  }

  /// 나란히 놓은 사진 두세 장: 높이가 같고, 폭은 사진 모양(폭이 높이의 몇 배인지, 열 배 한 수)대로 나눕니다.
  /// 막 쓴 글의 미리보기에는 모양이 없어 똑같이 나눕니다.
  Widget _sideBySide(BuildContext context, List<dom.Element> elements) {
    int shapeOf(dom.Element element) =>
        element.classes
            .map(
                (name) => int.tryParse(_shape.firstMatch(name)?.group(1) ?? ''))
            .nonNulls
            .firstOrNull
            ?.clamp(3, 30) ??
        10;
    final photos = elements.where((element) =>
        element.localName == 'img' && element.attributes['src'] != null ||
        element.querySelector('img[src]') != null);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        for (final (i, photo) in photos.indexed) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
              flex: shapeOf(photo),
              child: _figure(context, photo, shape: shapeOf(photo) / 10)),
        ],
      ],
    );
  }

  /// 할 일 한 줄: 네모 칸과 내용. 한 일은 채운 칸에 흐린 글자와 줄.
  Widget _task(BuildContext context, bool done, String content) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.only(top: 3, right: 8),
          child: Icon(done ? Icons.check_box : Icons.check_box_outline_blank,
              size: 20,
              semanticLabel: done ? '완료' : '할 일',
              color: done ? colors.primary : colors.outline),
        ),
        Expanded(
          child: RichBody(content,
              api: api,
              style: done
                  ? (style ?? const TextStyle()).copyWith(
                      color: colors.onSurfaceVariant,
                      decoration: TextDecoration.lineThrough)
                  : style),
        ),
      ]),
    );
  }
}
