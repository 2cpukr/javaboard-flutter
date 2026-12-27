import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:highlight/highlight_core.dart';
import 'package:highlight/languages/bash.dart';
import 'package:highlight/languages/cpp.dart';
import 'package:highlight/languages/dockerfile.dart';
import 'package:highlight/languages/ini.dart';
import 'package:highlight/languages/java.dart';
import 'package:highlight/languages/javascript.dart';
import 'package:highlight/languages/json.dart';
import 'package:highlight/languages/nginx.dart';
import 'package:highlight/languages/php.dart';
import 'package:highlight/languages/python.dart';
import 'package:highlight/languages/sql.dart';
import 'package:highlight/languages/xml.dart';
import 'package:highlight/languages/yaml.dart';

import 'toast.dart';

/// 글 속 코드: 구석의 아이콘으로 한 번에 복사하고, 웹(`code-view.js`)처럼 어떤 언어인지 짐작해
/// 낱말에 색을 입힙니다. 긴 줄은 옆으로 밀어 봅니다.
class CodeBlock extends StatefulWidget {
  const CodeBlock(this.code, {super.key, this.style});

  final String code;
  final TextStyle? style;

  @override
  State<CodeBlock> createState() => _CodeBlockState();
}

class _CodeBlockState extends State<CodeBlock> {
  /// 이보다 긴 코드는 색 없이 보입니다.
  static const _longest = 20000;

  static final _highlight = Highlight()
    ..registerLanguages({
      'bash': bash,
      'cpp': cpp,
      'dockerfile': dockerfile,
      'ini': ini,
      'java': java,
      'javascript': javascript,
      'json': json,
      'nginx': nginx,
      'php': php,
      'python': python,
      'sql': sql,
      'xml': xml,
      'yaml': yaml,
    });

  /// 낱말의 종류마다 색: 밝은 화면, 어두운 화면.
  static const _comment = (Color(0xff64748b), Color(0xff94a3b8));
  static const _string = (Color(0xff15803d), Color(0xff86efac));
  static const _number = (Color(0xffc2410c), Color(0xfffdba74));
  static const _keyword = (Color(0xff1d4ed8), Color(0xff93c5fd));
  static const _name = (Color(0xff7e22ce), Color(0xffc4b5fd));
  static const _colors = {
    'comment': _comment,
    'quote': _comment,
    'meta': _comment,
    'string': _string,
    'regexp': _string,
    'number': _number,
    'literal': _number,
    'symbol': _number,
    'bullet': _number,
    'keyword': _keyword,
    'built_in': _keyword,
    'attribute': _keyword,
    'section': _keyword,
    'name': _keyword,
    'type': _keyword,
    'attr': _name,
    'variable': _name,
    'template-variable': _name,
    'title': _name,
  };

  late List<Node> _words = _read();

  @override
  void didUpdateWidget(CodeBlock old) {
    super.didUpdateWidget(old);
    if (old.code != widget.code) _words = _read();
  }

  List<Node> _read() {
    final plain = [Node(value: widget.code)];
    if (widget.code.length > _longest) return plain;
    try {
      final guess = _highlight.parse(widget.code, autoDetection: true);
      // 명령어는 한두 낱말뿐일 때가 많습니다.
      final sure = (guess.relevance ?? 0) >= (guess.language == 'bash' ? 1 : 2);
      return sure ? guess.nodes ?? plain : plain;
    } catch (_) {
      // 색은 없어도 되지만 코드는 보여야 합니다.
      return plain;
    }
  }

  TextSpan _span(Node node, bool dark) {
    final color = _colors[node.className];
    return TextSpan(
      text: node.value,
      style:
          color == null ? null : TextStyle(color: dark ? color.$2 : color.$1),
      children: [
        for (final child in node.children ?? <Node>[]) _span(child, dark)
      ],
    );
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
            TextSpan(children: [
              for (final node in _words)
                _span(node, theme.brightness == Brightness.dark)
            ]),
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
