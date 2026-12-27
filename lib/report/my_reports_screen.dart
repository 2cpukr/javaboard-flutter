import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../notification/destination.dart';
import '../widgets/paged_list.dart';
import '../widgets/shown_values.dart';

/// 신고: 내가 신고한 글·댓글·쪽지와 처리 상태(새것부터).
class MyReportsScreen extends StatelessWidget {
  const MyReportsScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final small = theme.textTheme.bodySmall;
    return Scaffold(
      appBar: AppBar(title: const Text('신고')),
      body: PagedList<Map<String, dynamic>>(
        emptyText: '신고한 내역이 없습니다.',
        load: (page) async =>
            pageOf(await session.api.get('/api/v1/me/reports?page=$page')),
        itemBuilder: (context, row) {
          final open = row['open'] == true;
          final target = row['target'] as Map<String, dynamic>?;
          return ListTile(
            title: Text(
              '[${row['kind']}] ${row['summary'] ?? ''}',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text('${row['reason'] ?? ''}   ${noSeconds(row['time'])}',
                style: small),
            trailing: Chip(
              visualDensity: VisualDensity.compact,
              label: Text('${row['status'] ?? ''}'),
              backgroundColor: open
                  ? theme.colorScheme.secondaryContainer
                  : theme.colorScheme.surfaceContainerHighest,
            ),
            onTap: target == null
                ? null
                : () => openDestination(context, session, target),
          );
        },
      ),
    );
  }
}
