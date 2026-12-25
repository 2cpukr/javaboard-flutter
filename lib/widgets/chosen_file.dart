import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../photo_turn.dart';

/// 올리려고 고른 파일 한 줄(글쓰기, 쪽지 쓰기): 작은 그림, 이름, 크기, 돌리기([onTurn], 돌릴 수 있는
/// 사진만)와 빼기.
class ChosenFile extends StatelessWidget {
  const ChosenFile(this.file, {super.key, this.onTurn, this.onRemove});

  final UploadFile file;
  final VoidCallback? onTurn;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        contentPadding: EdgeInsets.zero,
        leading: _FilePicture(file),
        title: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
        subtitle: Text(sizeText(file.bytes.length)),
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          if (canTurnPhoto(file.bytes))
            IconButton(
              tooltip: '오른쪽으로 90도 돌리기',
              icon: const Icon(Icons.rotate_right),
              onPressed: onTurn,
            ),
          IconButton(
            tooltip: '첨부 빼기',
            icon: const Icon(Icons.close),
            onPressed: onRemove,
          ),
        ]),
      );

  static String sizeText(int bytes) => bytes >= 1024 * 1024
      ? '${(bytes / 1024 / 1024).toStringAsFixed(1)}MB'
      : '${(bytes / 1024).ceil()}KB';
}

/// 고른 파일의 작은 그림(사진이 아니면 아이콘).
class _FilePicture extends StatelessWidget {
  const _FilePicture(this.file);

  final UploadFile file;

  static const _icon = Icon(Icons.upload_file);

  @override
  Widget build(BuildContext context) {
    if (!canTurnPhoto(file.bytes)) return _icon;
    final bytes = file.bytes;
    return ClipRRect(
      borderRadius: BorderRadius.circular(6),
      child: Image.memory(
        bytes is Uint8List ? bytes : Uint8List.fromList(bytes),
        width: 44,
        height: 44,
        cacheWidth: 176,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        excludeFromSemantics: true,
        errorBuilder: (_, __, ___) => _icon,
      ),
    );
  }
}
