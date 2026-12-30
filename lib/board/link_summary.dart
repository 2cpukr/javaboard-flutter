import 'dart:async';

import 'package:flutter/material.dart';

import '../widgets/faint_color.dart';
import '../widgets/linked_text.dart';

/// 글 속 링크가 무엇인지 알려 주는 AI의 짧은 요약(서버 `article.links`).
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

  /// 한국어가 아닌 페이지라 "한국어로 자세히 보기"가 있습니다(서버 0.7.44부터).
  final bool more;
}

/// "한국어로 자세히 보기"를 펴면 서버가 주는 것: 줄들, 없으면 까닭.
class LinkDetail {
  const LinkDetail(this.lines, {this.problem});

  factory LinkDetail.from(Map<String, dynamic> json) => LinkDetail(
      [for (final line in (json['lines'] as List?) ?? const []) '$line'],
      problem: json['problem'] as String?);

  final List<String> lines;
  final String? problem;
}

typedef OpenLinkDetail = Future<LinkDetail> Function(LinkSummary summary);

/// 글의 링크 요약들과, 내 글이면 요약을 지우는 일.
class LinkSummaries {
  const LinkSummaries(this.all, {this.onRemove, this.onOpen});

  static const none = LinkSummaries([]);

  final List<LinkSummary> all;
  final void Function(LinkSummary summary)? onRemove;

  /// "한국어로 자세히 보기"를 처음 펼 때 서버에 묻습니다.
  final OpenLinkDetail? onOpen;

  LinkSummary? of(String? address) =>
      all.where((summary) => summary.address == address).firstOrNull;
}

/// 한 줄에 홀로 있는 주소와 그 아래 세로줄 옆의 요약. 주소는 누르고 요약은 읽기만 합니다(웹과 같은 모양).
class LinkWithSummary extends StatelessWidget {
  const LinkWithSummary(this.summary,
      {super.key, this.style, this.onRemove, this.onOpen});

  final LinkSummary summary;
  final TextStyle? style;
  final VoidCallback? onRemove;
  final OpenLinkDetail? onOpen;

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
            if (summary.more && onOpen != null)
              _LinkMore(
                  key: ValueKey(summary.address),
                  open: () => onOpen!(summary),
                  style: read),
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

/// 요약 아랫줄의 "한국어로 자세히 보기". 처음 누를 때 한 번 묻고, 그 뒤에는 접고 펴기만 합니다(웹과 같은 모양).
class _LinkMore extends StatefulWidget {
  const _LinkMore({super.key, required this.open, this.style});

  final Future<LinkDetail> Function() open;
  final TextStyle? style;

  @override
  State<_LinkMore> createState() => _LinkMoreState();
}

class _LinkMoreState extends State<_LinkMore> {
  List<String> _lines = const [];
  bool _open = false;
  bool _asking = false;

  /// 기다리는 중이거나 안 된 까닭.
  String? _note;

  Future<void> _press() async {
    if (_asking) return;
    if (_lines.isNotEmpty) {
      setState(() => _open = !_open);
      return;
    }
    _asking = true;
    // 이미 만든 것은 바로 와서, 기다리라는 말이 번쩍이지 않게 조금 뒤에 보입니다.
    final slow = Timer(const Duration(milliseconds: 300), () {
      if (mounted) setState(() => _note = '원문을 읽고 정리하는 중...');
    });
    LinkDetail answer;
    try {
      answer = await widget.open();
    } catch (e) {
      answer = LinkDetail(const [], problem: '$e');
    } finally {
      slow.cancel();
      _asking = false;
    }
    if (!mounted) return;
    setState(() {
      _lines = answer.lines;
      _open = _lines.isNotEmpty;
      _note = _open ? null : answer.problem ?? '지금은 정리하지 못했습니다. 나중에 다시 눌러 주세요.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final faint = Theme.of(context).colorScheme.onSurfaceVariant;
    final style = widget.style;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Semantics(
        button: true,
        expanded: _open,
        child: InkWell(
          onTap: _press,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Transform.translate(
                  offset: const Offset(-6, 0),
                  child: Icon(_open ? Icons.arrow_drop_down : Icons.arrow_right,
                      size: 24, color: faint)),
              Flexible(
                child: Transform.translate(
                    offset: const Offset(-8, 0),
                    child: Text(_open ? '접기' : '한국어로 자세히 보기',
                        style: style?.copyWith(color: faint))),
              ),
            ]),
          ),
        ),
      ),
      if (_note case final note?)
        Semantics(
            liveRegion: true,
            child: Text(note, style: style?.copyWith(color: faint))),
      if (_open)
        for (final line in _lines)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              SizedBox(
                  width: 16,
                  child: ExcludeSemantics(child: Text('•', style: style))),
              Expanded(child: Text(line, style: style)),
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
