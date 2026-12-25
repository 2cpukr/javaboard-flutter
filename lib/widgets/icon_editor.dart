import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// 내 닉네임 아이콘(GET·POST·DELETE /api/v1/me/icon).
/// 관리자가 아이콘 기능을 끄면 404라 칸 전체를 숨깁니다.
class IconEditor extends StatefulWidget {
  const IconEditor({super.key, required this.api, required this.nickname});

  static const path = '/api/v1/me/icon';

  final ApiClient api;
  final String nickname;

  @override
  State<IconEditor> createState() => _IconEditorState();
}

class _IconEditorState extends State<IconEditor> {
  Map<String, dynamic>? _icon;
  bool _hidden = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final json =
          await widget.api.get(IconEditor.path) as Map<String, dynamic>;
      if (mounted) setState(() => _icon = json);
    } on ApiException catch (e) {
      if (e.notFound && mounted) setState(() => _hidden = true);
    } catch (_) {
      if (mounted) setState(() => _hidden = true);
    }
  }

  Future<void> _run(Future<dynamic> Function() action) async {
    setState(() => _busy = true);
    try {
      final json = await action();
      if (mounted && json is Map<String, dynamic>) {
        setState(() => _icon = json);
      }
    } catch (e) {
      // 서버의 거절 문구(형식, 크기 등)를 그대로 보여 줍니다.
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _pick() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['png', 'gif', 'webp'],
    );
    if (file == null) return;
    final bytes = await file.readAsBytes();
    if (!mounted) return;
    await _run(
        () => widget.api.upload(IconEditor.path, 'file', bytes, file.name));
  }

  @override
  Widget build(BuildContext context) {
    if (_hidden) return const SizedBox.shrink();
    final icon = _icon;
    if (icon == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final url = icon['iconUrl'] as String?;
    final height = (icon['height'] as num?)?.toDouble() ?? 20;
    final maxWidth = (icon['maxWidth'] as num?)?.toDouble() ?? 80;
    final maxKb = (icon['maxKb'] as num?)?.toInt();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('닉네임 아이콘', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        if (url != null)
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Image.network(
              widget.api.resolve(url),
              key: ValueKey(url),
              height: height,
              fit: BoxFit.contain,
              semanticLabel: widget.nickname,
              errorBuilder: (_, __, ___) =>
                  const Icon(Icons.broken_image_outlined, size: 20),
            ),
          )
        else
          Text('아이콘이 없습니다.', style: theme.textTheme.bodyMedium),
        const SizedBox(height: 4),
        Text(
          '아이콘이 있으면 글과 댓글에 닉네임 대신 보입니다. '
          'PNG·GIF·WebP${maxKb != null ? ', ${maxKb}KB 이하' : ''}.',
          style: theme.textTheme.bodySmall,
        ),
        const SizedBox(height: 8),
        Wrap(spacing: 8, children: [
          FilledButton.tonal(
            onPressed: _busy ? null : _pick,
            child: Text(url == null ? '아이콘 올리기' : '아이콘 바꾸기'),
          ),
          if (url != null)
            OutlinedButton(
              onPressed: _busy
                  ? null
                  : () => _run(() => widget.api.delete(IconEditor.path)),
              child: const Text('아이콘 지우기'),
            ),
        ]),
      ],
    );
  }
}
