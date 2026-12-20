import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// 서버의 사진을 로그인 토큰과 함께 받아 보여 줍니다(회원만 보는 게시판의 사진도 보이게).
/// 다른 사이트의 사진에는 토큰을 보내지 않습니다.
class AuthImage extends StatefulWidget {
  const AuthImage(this.url, {super.key, required this.api, this.label});

  final String url;
  final ApiClient api;

  /// 낭독기가 읽을 설명(사진 설명이나 파일 이름).
  final String? label;

  @override
  State<AuthImage> createState() => _AuthImageState();
}

class _AuthImageState extends State<AuthImage> {
  late Future<Uint8List> _bytes = widget.api.getBytes(widget.url);

  @override
  void didUpdateWidget(AuthImage old) {
    super.didUpdateWidget(old);
    if (old.url != widget.url) _bytes = widget.api.getBytes(widget.url);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FutureBuilder<Uint8List>(
      future: _bytes,
      builder: (context, snap) {
        if (snap.hasError) return _failed(theme);
        if (!snap.hasData) {
          return Container(
            height: 160,
            alignment: Alignment.center,
            color: theme.colorScheme.surfaceContainerHighest,
            child: const CircularProgressIndicator(),
          );
        }
        return Image.memory(
          snap.data!,
          fit: BoxFit.contain,
          semanticLabel: widget.label,
          errorBuilder: (_, __, ___) => _failed(theme),
        );
      },
    );
  }

  Widget _failed(ThemeData theme) => Container(
        height: 80,
        alignment: Alignment.center,
        color: theme.colorScheme.surfaceContainerHighest,
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(Icons.broken_image_outlined, color: theme.disabledColor),
          const SizedBox(width: 8),
          Text('사진을 불러오지 못했습니다.', style: theme.textTheme.bodySmall),
        ]),
      );
}
