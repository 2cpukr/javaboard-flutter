import 'package:flutter/material.dart';

/// 앱의 흐린 색 하나: 읽은 글의 제목(사용자가 고른 모양, 웹보다 연함), 꺼진 아이콘.
Color faintColor(BuildContext context) =>
    Theme.of(context).colorScheme.outline.withValues(alpha: 0.72);
