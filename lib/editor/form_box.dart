import 'package:flutter/material.dart';

/// 글쓰기 화면의 상자 하나: 칸([children]) 사이는 선으로만 나눕니다(사용자 결정 2026-12-27, 웹과 같음).
class FormBox extends StatelessWidget {
  const FormBox({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final line = Theme.of(context).colorScheme.outlineVariant;
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border.all(color: line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        for (final (i, child) in children.indexed) ...[
          if (i > 0) Divider(height: 1, color: line),
          child,
        ],
      ]),
    );
  }
}
