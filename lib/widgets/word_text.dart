import 'package:flutter/material.dart';

import 'faint_color.dart';

/// 한글 낱말이 줄 끝에서 꺾이지 않는 글자(웹의 word-break: keep-all처럼). 두 줄이 될 수 있는
/// 제목에 씁니다.
class WordText extends StatelessWidget {
  const WordText(this.text,
      {super.key,
      this.lead,
      this.tail,
      this.style,
      this.strut,
      this.maxLines,
      this.struck = false,
      this.textAlign})
      : assert(lead == null || tail == null);

  final String text;

  /// 첫 글자 앞에 두는 작은 아이콘(비밀글 자물쇠).
  final Widget? lead;

  /// 마지막 낱말 바로 뒤에 붙는 것과 그 폭(목록의 댓글 수). [maxLines]를 넘으면 글자만 줄이고 이것은 남깁니다.
  final ({Widget child, double width})? tail;
  final TextStyle? style;
  final StrutStyle? strut;

  /// 주면 이보다 긴 글자는 …로 줄입니다.
  final int? maxLines;
  final TextAlign? textAlign;

  /// 글자에 취소선([tail] 앞의 빈칸에는 긋지 않음). 가늘고 흐린 제목보다도 연합니다(사용자 결정 2027-01-01, 웹과 같음).
  final bool struck;

  static Color _lineColor(BuildContext context) {
    final faint = faintColor(context);
    return faint.withValues(alpha: faint.a * 0.55);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = MediaQuery.textScalerOf(context).scale(
            style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize!);
        // 글자 하나의 폭은 글자 크기를 넘지 않으니, 이만큼 넓으면 한 줄이라 꺾일 일이 없습니다.
        final length = text.length + (lead == null ? 0 : 2);
        final wraps = length * size + (tail?.width ?? 0) > box.maxWidth;
        final shown = wraps
            ? tail == null || maxLines == null
                ? keepWords(text)
                : _cut(context, box.maxWidth)
            : text;
        return Text.rich(
            TextSpan(children: [
              if (lead != null)
                WidgetSpan(
                    alignment: PlaceholderAlignment.middle, child: lead!),
              TextSpan(
                  text: tail == null || struck ? shown : '$shown$_glue',
                  style: struck
                      ? TextStyle(
                          decoration: TextDecoration.lineThrough,
                          decorationThickness: 0.8,
                          decorationColor: _lineColor(context))
                      : null,
                  semanticsLabel: wraps || tail != null ? text : null),
              if (tail != null && struck) const TextSpan(text: _glue),
              if (tail != null)
                WidgetSpan(
                    alignment: PlaceholderAlignment.middle, child: tail!.child),
            ]),
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            textAlign: textAlign,
            strutStyle: strut,
            style: style);
      });

  /// [tail]까지 [maxLines]줄에 들어가는 만큼의 글자. 모자라면 끝을 …로 줄입니다.
  String _cut(BuildContext context, double width) {
    final painter = TextPainter(
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
        strutStyle: strut,
        maxLines: maxLines);
    bool fits(String shown) {
      painter
        ..text = TextSpan(
            style: DefaultTextStyle.of(context).style.merge(style),
            children: [
              TextSpan(text: '$shown$_glue'),
              const WidgetSpan(
                  alignment: PlaceholderAlignment.middle,
                  child: SizedBox.shrink()),
            ])
        ..setPlaceholderDimensions([
          PlaceholderDimensions(
              size: Size(tail!.width, 1),
              alignment: PlaceholderAlignment.middle),
        ])
        ..layout(maxWidth: width);
      return !painter.didExceedMaxLines;
    }

    try {
      final whole = keepWords(text);
      if (fits(whole)) return whole;
      final letters = text.characters.toList();
      String upTo(int count) =>
          '${keepWords(letters.take(count).join().trimRight())}…';
      var low = 0;
      var high = letters.length - 1;
      while (low < high) {
        final middle = (low + high + 1) ~/ 2;
        fits(upTo(middle)) ? low = middle : high = middle - 1;
      }
      return upTo(low);
    } finally {
      painter.dispose();
    }
  }

  /// 앞의 낱말과 [tail] 사이에서 줄이 바뀌지 않게.
  static const _glue = '\u2060';
}

/// 붙여 쓴 한글 사이에 보이지 않는 글자(U+2060)를 넣어, 줄이 띄어쓰기에서만 바뀌게 합니다.
String keepWords(String text) => text.replaceAllMapped(
    RegExp(r'\S(?=[가-힣])|[가-힣](?=\S)'), (m) => '${m[0]}\u2060');
