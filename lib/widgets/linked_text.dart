import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';

/// 프로필 글처럼 주소 부분만 링크인 글. http(s) 주소만 열고, 나머지는 글자로 보여 줍니다.
class LinkedText extends StatefulWidget {
  const LinkedText(this.parts, {super.key, this.style});

  final List<TextPart> parts;
  final TextStyle? style;

  @override
  State<LinkedText> createState() => _LinkedTextState();
}

class _LinkedTextState extends State<LinkedText> {
  final _recognizers = <TapGestureRecognizer>[];

  @override
  void dispose() {
    for (final r in _recognizers) {
      r.dispose();
    }
    super.dispose();
  }

  static bool _openable(String? href) =>
      href != null &&
      RegExp(r'^https?://', caseSensitive: false).hasMatch(href);

  @override
  Widget build(BuildContext context) {
    for (final r in _recognizers) {
      r.dispose();
    }
    _recognizers.clear();
    final linkColor = Theme.of(context).colorScheme.primary;
    return Text.rich(
      TextSpan(
        style: widget.style,
        children: [
          for (final part in widget.parts)
            if (_openable(part.href))
              TextSpan(
                text: part.text,
                style: TextStyle(
                    color: linkColor, decoration: TextDecoration.underline),
                recognizer: (TapGestureRecognizer()
                      ..onTap = () => launchUrl(Uri.parse(part.href!),
                          mode: LaunchMode.externalApplication))
                    .also(_recognizers.add),
              )
            else
              TextSpan(text: part.text),
        ],
      ),
    );
  }
}

extension<T> on T {
  T also(void Function(T) action) {
    action(this);
    return this;
  }
}
