import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';
import '../widgets/linked_text.dart';

/// 글 속 링크가 무엇인지 알려 주는 AI의 짧은 요약(서버 `article.links`).
class LinkSummary {
  const LinkSummary(
      {required this.address,
      this.source,
      required this.title,
      required this.summary});

  factory LinkSummary.from(Map<String, dynamic> json) => LinkSummary(
        address: (json['address'] as String?) ?? '',
        source: json['source'] as String?,
        title: (json['title'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
      );

  static List<LinkSummary> listFrom(Object? json) => json is List
      ? json.map((e) => LinkSummary.from(e as Map<String, dynamic>)).toList()
      : const [];

  final String address;

  /// 신문사, 블로그 이름. 모르면 null.
  final String? source;
  final String title;
  final String summary;
}

/// 글의 링크 요약들과, 내 글이면 요약을 지우는 일.
class LinkSummaries {
  const LinkSummaries(this.all, {this.onRemove});

  static const none = LinkSummaries([]);

  final List<LinkSummary> all;
  final void Function(LinkSummary summary)? onRemove;

  LinkSummary? of(String? address) =>
      all.where((summary) => summary.address == address).firstOrNull;
}

/// 한 줄에 홀로 있는 주소와 그 아래 세로줄 옆의 요약. 주소는 누르고 요약은 읽기만 합니다(웹과 같은 모양).
class LinkWithSummary extends StatelessWidget {
  const LinkWithSummary(this.summary, {super.key, this.style, this.onRemove});

  final LinkSummary summary;
  final TextStyle? style;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    final read = theme.textTheme.bodyMedium?.copyWith(height: 1.5);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LinkedText([TextPart(summary.address, summary.address)], style: style),
      Container(
        margin: const EdgeInsets.only(top: 4, bottom: 8),
        padding: const EdgeInsets.only(left: 12),
        decoration: BoxDecoration(
            border: Border(
                left: BorderSide(
                    width: 3, color: theme.colorScheme.outlineVariant))),
        child: Stack(children: [
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
              padding: EdgeInsets.only(right: onRemove == null ? 0 : 28),
              child: Row(children: [
                Expanded(
                    child: Text(summary.source ?? '',
                        style: small?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant))),
                Text('AI 요약',
                    style: small?.copyWith(color: faintTextColor(context))),
              ]),
            ),
            Text(summary.title,
                style: read?.copyWith(fontWeight: FontWeight.w600)),
            Text(summary.summary, style: read),
          ]),
          // 누르는 곳은 손가락만큼 넓게, 보이는 ×는 작게.
          if (onRemove != null)
            Positioned(
              top: 0,
              right: 0,
              child: Semantics(
                button: true,
                label: '요약 지우기: ${summary.title}',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onRemove,
                  child: SizedBox.square(
                    dimension: 48,
                    child: Align(
                        alignment: Alignment.topRight,
                        child: Icon(Icons.close,
                            size: 18, color: faintTextColor(context))),
                  ),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// 글자만 있는 글: 홀로 있는 주소 아래에 요약을 넣고, 나머지는 그대로 보여 줍니다.
class TextWithSummaries extends StatelessWidget {
  const TextWithSummaries(this.text,
      {super.key, this.summaries = LinkSummaries.none, this.style});

  final String text;
  final LinkSummaries summaries;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    if (summaries.all.isEmpty) return LinkedText(linkParts(text), style: style);
    final pieces = <Widget>[];
    final lines = <String>[];
    void flush() {
      if (lines.isEmpty) return;
      pieces.add(LinkedText(linkParts(lines.join('\n')), style: style));
      lines.clear();
    }

    for (final line in text.split('\n')) {
      final summary = summaries.of(line.trim());
      if (summary == null) {
        lines.add(line);
        continue;
      }
      flush();
      pieces.add(LinkWithSummary(summary,
          style: style,
          onRemove: summaries.onRemove == null
              ? null
              : () => summaries.onRemove!(summary)));
    }
    flush();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: pieces);
  }
}
