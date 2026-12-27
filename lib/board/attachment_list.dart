import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../widgets/toast.dart';
import 'article_models.dart';

/// 받은 파일을 기기에 저장합니다(저장할 곳을 고르는 창이 뜸). 취소하면 false.
typedef SaveFile = Future<bool> Function(String name, Uint8List bytes);

Future<bool> _saveOnDevice(String name, Uint8List bytes) async =>
    await FilePicker.saveFile(fileName: name, bytes: bytes) != null;

/// 글의 첨부 파일 목록(사진 아닌 파일). 누르면 로그인 토큰과 함께 받아(회원만 받는 파일도) 기기에
/// 저장합니다.
class AttachmentList extends StatefulWidget {
  const AttachmentList(
      {super.key,
      required this.files,
      required this.api,
      required this.canDownload,
      this.save = _saveOnDevice});

  final List<Attachment> files;
  final ApiClient api;
  final bool canDownload;

  /// 테스트에서 바꿉니다.
  final SaveFile save;

  @override
  State<AttachmentList> createState() => _AttachmentListState();
}

class _AttachmentListState extends State<AttachmentList> {
  /// 지금 받고 있는 파일.
  int? _receiving;

  Future<void> _receive(Attachment file) async {
    setState(() => _receiving = file.id);
    try {
      final bytes = await widget.api.getBytes(file.downloadUrl!);
      final saved = await widget.save(file.name, bytes);
      if (saved && mounted) toast(context, '파일을 저장했습니다.');
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _receiving = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final canDownload = widget.canDownload;
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('첨부 파일 ${widget.files.length}', style: theme.textTheme.titleSmall),
        for (final file in widget.files)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.attach_file),
            title:
                Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(file.size),
            trailing: !canDownload || file.downloadUrl == null
                ? null
                : _receiving == file.id
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, semanticsLabel: '받는 중'))
                    : const Icon(Icons.download),
            onTap: canDownload && file.downloadUrl != null && _receiving == null
                ? () => _receive(file)
                : null,
          ),
        if (!canDownload)
          Text('파일을 받을 권한이 없습니다.', style: theme.textTheme.bodySmall),
      ],
    );
  }
}
