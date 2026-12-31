import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';
import '../widgets/linked_text.dart';

/// 글 속 링크가 무엇인지 알려 주는 AI의 짧은 요약(서버 `article.links`). X와 스레드의 글은 누구 글인지([source])만
/// 있고 제목과 요약이 비어 있고, 사이트가 요약하지 않기로 한 글(정치 등)은 요약만 비어 있습니다.
class LinkSummary {
  const LinkSummary(
      {required this.address,
      this.source,
      required this.title,
      required this.summary,
      this.more = false});

  factory LinkSummary.from(Map<String, dynamic> json) => LinkSummary(
        address: (json['address'] as String?) ?? '',
        source: json['source'] as String?,
        title: (json['title'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        more: json['more'] == true,
      );

  static List<LinkSummary> listFrom(Object? json) => json is List
      ? json.map((e) => LinkSummary.from(e as Map<String, dynamic>)).toList()
      : const [];

  final String address;

  /// 신문사, 블로그 이름. 모르면 null.
  final String? source;
  final String title;
  final String summary;

  /// 눌러 펼 요약이 있습니다.
  bool get summarized => title.isNotEmpty && summary.isNotEmpty;

  /// 한국어가 아닌 페이지라 펴면 한국어로 자세한 내용이 더 있습니다(서버 0.7.44부터).
  final bool more;
}

/// 해외 링크를 펴면 서버가 주는 자세한 내용. 만들지 못했으면 빕니다.
class LinkDetail {
  const LinkDetail(this.lines);

  factory LinkDetail.from(Map<String, dynamic> json) => LinkDetail(
      [for (final line in (json['lines'] as List?) ?? const []) '$line']);

  final List<String> lines;
}

typedef OpenLinkDetail = Future<LinkDetail> Function(LinkSummary summary);

/// 글의 링크 요약들과, 내 글이면 요약을 지우는 일.
class LinkSummaries {
  const LinkSummaries(this.all, {this.onRemove, this.onOpen});

  static const none = LinkSummaries([]);

  final List<LinkSummary> all;
  final void Function(LinkSummary summary)? onRemove;

  /// 해외 링크의 요약을 처음 펼 때 자세한 내용을 서버에 묻습니다.
  final OpenLinkDetail? onOpen;

  LinkSummary? of(String? address) =>
      all.where((summary) => summary.address == address).firstOrNull;
}

/// 한 줄에 홀로 있는 주소와 그 아래 세로줄 옆의 출처와 제목. 요약은 "AI 요약"을 눌러 폅니다(웹과 같은 모양).
/// 해외 링크는 처음 펼 때 한 번 묻고, 한국어로 자세한 내용이 짧은 요약 아래에 이어집니다.
class LinkWithSummary extends StatefulWidget {
  const LinkWithSummary(this.summary,
      {super.key, this.style, this.onRemove, this.onOpen});

  final LinkSummary summary;
  final TextStyle? style;
  final VoidCallback? onRemove;
  final OpenLinkDetail? onOpen;

  @override
  State<LinkWithSummary> createState() => _LinkWithSummaryState();
}

class _LinkWithSummaryState extends State<LinkWithSummary> {
  /// 누르는 곳의 크기. 보이는 글자와 ×는 작아도 손가락만큼 넓게.
  static const double _finger = 48;

  List<String> _lines = const [];
  bool _open = false;
  bool _asking = false;
  bool _slow = false;

  void _press() {
    setState(() => _open = !_open);
    if (_open) _askMore();
  }

  Future<void> _askMore() async {
    final ask = widget.onOpen;
    if (!widget.summary.more || ask == null || _asking || _lines.isNotEmpty) {
      return;
    }
    _asking = true;
    // 이미 만든 것은 바로 와서, 기다리라는 말이 번쩍이지 않게 조금 뒤에 보입니다.
    final slow = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _slow = true);
    });
    var lines = const <String>[];
    try {
      lines = (await ask(widget.summary)).lines;
    } catch (_) {
      // 짧은 요약은 이미 보이므로 알리지 않고, 다음에 펼 때 다시 묻습니다.
    }
    slow.cancel();
    _asking = false;
    if (!mounted) return;
    setState(() {
      _slow = false;
      _lines = lines;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = widget.summary;
    final small = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    final read = theme.textTheme.bodyMedium?.copyWith(height: 1.5);
    final mine = widget.onRemove != null;
    final folded = summary.summarized;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      LinkedText([TextPart(summary.address, summary.address)],
          style: widget.style),
      Stack(children: [
        // ×를 누를 자리.
        if (mine) const SizedBox(height: _finger),
        Container(
          margin: const EdgeInsets.only(top: 4, bottom: 8),
          padding: const EdgeInsets.only(left: 12),
          decoration: BoxDecoration(
              border: Border(
                  left: BorderSide(
                      width: 3, color: theme.colorScheme.outlineVariant))),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            _head(small, folded: folded, mine: mine),
            if (summary.title.isNotEmpty)
              Text(summary.title,
                  style: read?.copyWith(fontWeight: FontWeight.w600)),
            if (_open) ...[
              Text(summary.summary, style: read),
              if (_slow)
                Semantics(
                    liveRegion: true,
                    child: Text('원문을 읽고 정리하는 중...',
                        style: read?.copyWith(color: small?.color))),
              for (final line in _lines) _line(line, read),
            ],
          ]),
        ),
        // 누르는 곳은 보이는 것보다 넓게, 같은 줄을 한 번 더 덮어서.
        Positioned(
          top: 0,
          left: 15,
          right: 0,
          child: _head(small, folded: folded, mine: mine, press: true),
        ),
      ]),
    ]);
  }

  /// 출처와 바로 옆의 "AI 요약", 내 글이면 ×. [press]면 같은 자리에 보이지 않는 누르는 곳만 놓습니다.
  Widget _head(TextStyle? style,
      {required bool folded, required bool mine, bool press = false}) {
    final summary = widget.summary;
    Widget words(String text) => press
        ? Opacity(
            opacity: 0,
            child: ExcludeSemantics(
                child: RichText(
                    text: TextSpan(text: text, style: style),
                    textScaler: MediaQuery.textScalerOf(context))))
        : Text(text, style: style);
    final opener = Row(mainAxisSize: MainAxisSize.min, children: [
      const SizedBox(width: 8),
      SizedBox(
        width: 18,
        height: 16,
        child: press
            ? null
            : OverflowBox(
                maxWidth: 24,
                maxHeight: 24,
                child: Icon(_open ? Icons.arrow_drop_down : Icons.arrow_right,
                    size: 24, color: style?.color),
              ),
      ),
      words('AI 요약'),
    ]);
    return Row(
        crossAxisAlignment:
            press ? CrossAxisAlignment.start : CrossAxisAlignment.center,
        children: [
          Flexible(
              child: IgnorePointer(
                  ignoring: press, child: words(summary.source ?? ''))),
          if (folded)
            press
                ? _pressable(
                    label: 'AI 요약: ${summary.title}',
                    expanded: _open,
                    onTap: _press,
                    child: SizedBox(height: _finger, child: opener))
                : ExcludeSemantics(child: opener),
          if (mine)
            press
                ? _pressable(
                    label:
                        '요약 지우기: ${summary.title.isNotEmpty ? summary.title : summary.source ?? ''}',
                    onTap: widget.onRemove!,
                    child: const SizedBox.square(dimension: _finger))
                : SizedBox(
                    width: _finger,
                    height: 16,
                    child: OverflowBox(
                        maxHeight: 18,
                        alignment: const Alignment(-0.5, 0),
                        child: Icon(Icons.close,
                            size: 18, color: faintTextColor(context)))),
        ]);
  }

  static Widget _pressable(
          {required String label,
          bool? expanded,
          required VoidCallback onTap,
          required Widget child}) =>
      Semantics(
        container: true,
        button: true,
        label: label,
        expanded: expanded,
        child: GestureDetector(
            behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
      );

  static Widget _line(String line, TextStyle? style) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(
              width: 16,
              child: ExcludeSemantics(child: Text('•', style: style))),
          Expanded(child: Text(line, style: style)),
        ]),
      );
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
          key: ValueKey('${pieces.length} ${summary.address}'),
          style: style,
          onOpen: summaries.onOpen,
          onRemove: summaries.onRemove == null
              ? null
              : () => summaries.onRemove!(summary)));
    }
    flush();
    return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch, children: pieces);
  }
}
