import 'package:flutter/material.dart';

/// 화면 위에 붙는 오류 안내 한 줄. 올리기 버튼 바로 아래에 두어 자판이 올라와 있어도 보입니다.
class ErrorBar extends StatelessWidget {
  const ErrorBar(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Container(
        width: double.infinity,
        color: colors.errorContainer,
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Text(text, style: TextStyle(color: colors.onErrorContainer)),
      ),
    );
  }
}
