import 'package:flutter/material.dart';

/// 필수 칸 이름: "제목 *"(별은 빨간색, 읽어 주는 기능에는 "제목 (필수)"). 웹의 `fragments/form :: requiredMark`와 같습니다.
/// `InputDecoration(label: RequiredLabel('제목'))`처럼 씁니다.
class RequiredLabel extends StatelessWidget {
  const RequiredLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$text (필수)',
      excludeSemantics: true,
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(text),
        Text(' *',
            style: TextStyle(color: Theme.of(context).colorScheme.error)),
      ]),
    );
  }
}

/// "* 표시는 필수 입력 항목입니다." 안내 줄. 웹처럼 폼 맨 아래, 저장 버튼이 폭 전체면 버튼 바로 위에 둡니다.
/// 회원가입에서는 웹처럼 칸 위에 둡니다.
class RequiredNote extends StatelessWidget {
  const RequiredNote(
      {super.key, this.padding = const EdgeInsets.only(top: 12)});

  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: padding,
      child: Text.rich(
        TextSpan(children: [
          TextSpan(
              text: '* ', style: TextStyle(color: theme.colorScheme.error)),
          const TextSpan(text: '표시는 필수 입력 항목입니다.'),
        ]),
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}
