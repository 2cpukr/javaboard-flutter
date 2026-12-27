import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/toast.dart';
import 'code_colors.dart';

/// 글 속 코드: 구석의 아이콘으로 한 번에 복사하고, 웹(`code-view.js`)처럼 어떤 언어인지 짐작해
/// 낱말에 색을 입힙니다([CodeColors], 찾는 동안과 모르는 언어는 색 없이). 긴 줄은 옆으로 밀어 봅니다.
class CodeBlock extends StatefulWidget {
  const CodeBlock(this.code, {super.key, this.style});

  final String code;
  final TextStyle? style;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  /// 낱말의 종류마다 색: 밝은 화면, 어두운 화면.
  static const _colors = {
    CodeColor.comment: (Color(0xff64748b), Color(0xff94a3b8)),
    CodeColor.string: (Color(0xff15803d), Color(0xff86efac)),
    CodeColor.number: (Color(0xffc2410c), Color(0xfffdba74)),
    CodeColor.keyword: (Color(0xff1d4ed8), Color(0xff93c5fd)),
    CodeColor.name: (Color(0xff7e22ce), Color(0xffc4b5fd)),
  };

  late CodeColors _finding;
  List<ColoredWord> _words = const [];

  @override
  void initState() {
    super.initState();
    _find();
  }

  @override
  void didUpdateWidget(CodeBlock old) {
    super.didUpdateWidget(old);
    if (old.code == widget.code) return;
    _finding.cancel();
    _words = const [];
    _find();
  }

  @override
  void dispose() {
    _finding.cancel();
    super.dispose();
  }

  void _find() => _finding =
      CodeColors(widget.code, (words) => setState(() => _words = words));

  List<TextSpan> _spans(bool dark) {
    final code = widget.code;
    final spans = <TextSpan>[];
    var at = 0;
    for (final (:start, :end, :color) in _words) {
      if (start > at) spans.add(TextSpan(text: code.substring(at, start)));
      final (light, night) = _colors[color]!;
      spans.add(TextSpan(
          text: code.substring(start, end),
          style: TextStyle(color: dark ? night : light)));
      at = end;
    }
    return spans..add(TextSpan(text: code.substring(at)));
  }

  Future<void> _copy() async {
    final messenger = ScaffoldMessenger.of(context);
    await Clipboard.setData(ClipboardData(text: widget.code));
    toastOn(messenger, const TextSpan(text: '복사했습니다.'));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          borderRadius: BorderRadius.circular(8)),
      child: Stack(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          // 긴 줄의 끝도 단추에 가리지 않게.
          padding: const EdgeInsets.fromLTRB(12, 14, 52, 14),
          child: Text.rich(
            TextSpan(children: _spans(theme.brightness == Brightness.dark)),
            softWrap: false,
            style: (widget.style ?? const TextStyle()).copyWith(
                fontFamily: 'monospace',
                fontFamilyFallback: const ['Menlo', 'Courier']),
          ),
        ),
        Positioned(
          top: 0,
          right: 0,
          child: IconButton(
            tooltip: '코드 복사',
            icon: const Icon(Icons.copy, size: 18),
            color: colors.onSurfaceVariant,
            onPressed: _copy,
          ),
        ),
      ]),
    );
  }
}
