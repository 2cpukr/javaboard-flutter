import 'package:flutter/material.dart';

/// 한글 낱말이 줄 끝에서 꺾이지 않는 글자(웹의 word-break: keep-all처럼). 두 줄이 될 수 있는
/// 제목에 씁니다.
class WordText extends StatelessWidget {
  const WordText(this.text,
      {super.key,
      this.lead,
      this.style,
      this.strut,
      this.maxLines,
      this.textAlign});

  final String text;

  /// 첫 글자 앞에 두는 작은 아이콘(비밀글 자물쇠).
  final Widget? lead;
  final TextStyle? style;
  final StrutStyle? strut;

  /// 주면 이보다 긴 글자는 …로 줄입니다.
  final int? maxLines;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) {
        final size = MediaQuery.textScalerOf(context).scale(
            style?.fontSize ?? DefaultTextStyle.of(context).style.fontSize!);
        // 글자 하나의 폭은 글자 크기를 넘지 않으니, 이만큼 넓으면 한 줄이라 꺾일 일이 없습니다.
        final length = text.length + (lead == null ? 0 : 2);
        final wraps = length * size > box.maxWidth;
        return Text.rich(
            TextSpan(children: [
              if (lead != null)
                WidgetSpan(
                    alignment: PlaceholderAlignment.middle, child: lead!),
              TextSpan(
                  text: wraps ? keepWords(text) : text,
                  semanticsLabel: wraps ? text : null),
            ]),
            maxLines: maxLines,
            overflow: maxLines == null ? null : TextOverflow.ellipsis,
            textAlign: textAlign,
            strutStyle: strut,
            style: style);
      });
}

/// 붙여 쓴 한글 사이에 보이지 않는 글자(U+2060)를 넣어, 줄이 띄어쓰기에서만 바뀌게 합니다.
String keepWords(String text) => text.replaceAllMapped(
    RegExp(r'\S(?=[가-힣])|[가-힣](?=\S)'), (m) => '${m[0]}\u2060');
