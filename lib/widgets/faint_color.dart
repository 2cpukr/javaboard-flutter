import 'package:flutter/material.dart';

/// 앱의 흐린 색 하나: 읽은 글의 제목(사용자가 고른 모양, 웹보다 연함), 꺼진 아이콘.
Color faintColor(BuildContext context) =>
    Theme.of(context).colorScheme.outline.withValues(alpha: 0.72);

/// 흐리게 두는 작은 글(날짜, 댓글 수 제목, 칸 이름). [faintColor]는 글자로 읽기에 옅어 대비 4.5를 지키는 색입니다.
Color faintTextColor(BuildContext context) {
  final colors = Theme.of(context).colorScheme;
  return Color.lerp(colors.onSurfaceVariant, colors.outline, 0.7)!;
}
