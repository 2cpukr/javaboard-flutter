import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import 'article_body.dart';

/// 글의 첨부 파일 목록(사진 아닌 파일). 누르면 받습니다.
class AttachmentList extends StatelessWidget {
  const AttachmentList(
      {super.key,
      required this.files,
      required this.api,
      required this.canDownload});

  final List<Attachment> files;
  final ApiClient api;
  final bool canDownload;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('첨부 파일 ${files.length}', style: theme.textTheme.titleSmall),
        for (final file in files)
          ListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.attach_file),
            title:
                Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(file.size),
            trailing: canDownload && file.downloadUrl != null
                ? const Icon(Icons.download)
                : null,
            onTap: canDownload && file.downloadUrl != null
                ? () => openLink(api, file.downloadUrl!)
                : null,
          ),
        if (!canDownload)
          Text('파일을 받을 권한이 없습니다.', style: theme.textTheme.bodySmall),
      ],
    );
  }
}
