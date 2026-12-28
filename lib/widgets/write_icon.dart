import 'package:flutter/material.dart';

/// 제목 줄 오른쪽 끝의 쓰기 아이콘(글쓰기, 쪽지 쓰기). 목록을 가리지 않게 떠 있는 버튼 대신 씁니다.
class WriteIcon extends StatelessWidget {
  const WriteIcon(this.label, {super.key, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButton(
        tooltip: label,
        iconSize: 28,
        icon: const Icon(Icons.edit_note),
        onPressed: onPressed,
      );
}
