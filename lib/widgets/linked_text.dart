import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

/// 주소 부분만 링크인 글(글 본문, 댓글, 프로필). http(s) 주소만 열고, 나머지는 글자로 보여 줍니다.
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

  /// 열 수 있는 주소. 아니면 null(글자로 보임).
  static Uri? _address(String? href) {
    final uri = href == null ? null : Uri.tryParse(href);
    return uri != null && (uri.isScheme('http') || uri.isScheme('https'))
        ? uri
        : null;
  }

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
            if (_address(part.href) case final address?
                when part.text.length > longAddress)
              WidgetSpan(
                alignment: PlaceholderAlignment.baseline,
                baseline: TextBaseline.alphabetic,
                child: LongAddress(part.text,
                    style: widget.style,
                    onTap: () => launchUrl(address,
                        mode: LaunchMode.externalApplication)),
              )
            else if (_address(part.href) case final address?)
              TextSpan(
                text: part.text,
                style: TextStyle(
                    color: linkColor, decoration: TextDecoration.underline),
                recognizer: (TapGestureRecognizer()
                      ..onTap = () => launchUrl(address,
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

/// 이보다 긴 주소는 [LongAddress]로 줄여 보입니다. 누르거나 복사하면 주소 전체입니다(웹과 같음).
const longAddress = 24;

/// 긴 주소. 휴대폰에서는 문장이 옆에 이어지게 짧게(28자쯤), 넓은 화면에서는 한 줄까지 보이고 "…"으로 끝납니다.
class LongAddress extends StatelessWidget {
  const LongAddress(this.address, {super.key, this.style, required this.onTap});

  final String address;
  final TextStyle? style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        link: true,
        child: GestureDetector(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width < 640
                    ? MediaQuery.textScalerOf(context).scale(14) * 16
                    : double.infinity),
            child: Text(address,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (style ?? const TextStyle()).copyWith(
                    color: Theme.of(context).colorScheme.primary,
                    decoration: TextDecoration.underline)),
          ),
        ),
      );
}

extension<T> on T {
  T also(void Function(T) action) {
    action(this);
    return this;
  }
}

final _scheme = RegExp('https?://', caseSensitive: false);

/// 주소에 들어가지 않는 글자.
final _outside = RegExp(r'''[\s<>"'`]''');
final _korean = RegExp(r'\p{Script=Hangul}', unicode: true);

/// 바로 뒤에 한글이 오면 문장이 이어지는 것("…html을")으로 보는 글자.
final _wordEnd = RegExp('[A-Za-z0-9()]');

/// 문장이 주소 뒤에 붙이는 부호.
const _punctuation = '.,;:!?([{)]}…·';

/// 글자만 있는 글을 주소(링크)와 나머지로 나눕니다. 웹(서버의 `LinkedText`)과 같은 규칙: 주소 뒤에 붙은 문장
/// 부호와 한글은 주소가 아니고, 주소 안에서 연 괄호를 닫는 괄호와 `/wiki/제온` 같은 한글은 주소입니다.
/// 일부러 길게 쓴 주소에서도 느려지지 않게 정규식 하나 대신 한 글자씩 봅니다.
List<TextPart> linkParts(String text) {
  final parts = <TextPart>[];
  var from = 0;
  var start = text.indexOf(_scheme);
  while (start >= 0) {
    var stop = start;
    while (stop < text.length && _inAddress(text, stop)) {
      stop++;
    }
    final end = _withoutPunctuation(text, start, stop);
    if (end - start > 'https://'.length) {
      if (start > from) parts.add(TextPart(text.substring(from, start), null));
      final address = text.substring(start, end);
      parts.add(TextPart(address, address));
      from = end;
    }
    start = text.indexOf(_scheme, stop);
  }
  if (from < text.length) parts.add(TextPart(text.substring(from), null));
  return parts;
}

bool _inAddress(String text, int i) =>
    !_outside.hasMatch(text[i]) &&
    !(_korean.hasMatch(text[i]) && _wordEnd.hasMatch(text[i - 1]));

/// [start]부터 [stop]까지에서 뒤에 붙은 문장 부호를 뺀 끝.
int _withoutPunctuation(String text, int start, int stop) {
  int bracket(int i) => switch (text[i]) { '(' => 1, ')' => -1, _ => 0 };
  var open = 0;
  for (var i = start; i < stop; i++) {
    open += bracket(i);
  }
  while (stop > start &&
      _punctuation.contains(text[stop - 1]) &&
      !(text[stop - 1] == ')' && open >= 0)) {
    stop--;
    open -= bracket(stop);
  }
  return stop;
}

/// 주소는 링크로 보이는 글 조각(프로필 글).
class TextPart {
  const TextPart(this.text, this.href);

  factory TextPart.from(Map<String, dynamic> json) =>
      TextPart((json['text'] as String?) ?? '', json['href'] as String?);

  final String text;
  final String? href;

  static List<TextPart> listFrom(Object? json) => json is List
      ? json.map((e) => TextPart.from(e as Map<String, dynamic>)).toList()
      : const [];
}
