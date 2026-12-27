import 'dart:math';

import 'package:flutter/material.dart';

/// 짧은 알림 상자의 배경색. 웹의 알림(`.site-toast`)과 같습니다.
const noticeColor = Color(0xFF465166);

/// 화면 아래에 짧은 안내를 띄웁니다. 앞의 안내가 남아 있으면 바로 바꿉니다(여러 번 하면 밀리지 않게).
void toast(BuildContext context, String text) =>
    toastOn(ScaffoldMessenger.of(context), TextSpan(text: text));

/// [toast]와 같고, 화면이 닫힌 뒤에도 띄울 수 있게 [messenger]를 받습니다. 일부만 굵은 글도 됩니다.
void toastOn(ScaffoldMessengerState messenger, InlineSpan text) {
  final context = messenger.context;
  messenger
    ..clearSnackBars()
    ..showSnackBar(SnackBar(
        behavior: SnackBarBehavior.floating,
        width: _width(context, text),
        content: Text.rich(text)));
}

/// 웹처럼 글자만큼만 넓게. 긴 글은 화면 양옆에 16씩 남기고 줄을 바꿉니다.
double _width(BuildContext context, InlineSpan text) {
  const side = 16.0;
  final painter = TextPainter(
      text: TextSpan(
          style: Theme.of(context).snackBarTheme.contentTextStyle,
          children: [text]),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context))
    ..layout();
  final wide = painter.width.ceilToDouble() + side * 2 + 1;
  painter.dispose();
  return min(wide, min(MediaQuery.sizeOf(context).width - side * 2, 480));
}
