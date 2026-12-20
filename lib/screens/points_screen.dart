import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/paged_list.dart';

/// 내 포인트: 잔액, 곧 사라질 포인트, 내역(새것부터). 위 버튼으로 포인트 정책을 봅니다.
class PointsScreen extends StatefulWidget {
  const PointsScreen({super.key, required this.session});

  final Session session;

  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  Map<String, dynamic>? _summary;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final summary = _summary;
    final soon = (summary?['expiringSoon'] as num?)?.toInt() ?? 0;
    return Scaffold(
      appBar: AppBar(
        title: const Text('포인트'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                builder: (_) => PointPolicyScreen(session: widget.session))),
            child: const Text('포인트 정책'),
          ),
        ],
      ),
      body: PagedList<Map<String, dynamic>>(
        emptyText: '포인트 내역이 없습니다.',
        header: summary == null
            ? null
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('내 포인트', style: theme.textTheme.labelMedium),
                    Text('${summary['balance'] ?? 0}점',
                        style: theme.textTheme.headlineMedium),
                    if (soon > 0)
                      Text('${summary['soonDays']}일 안에 $soon점이 사라집니다.',
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: theme.colorScheme.error)),
                  ],
                ),
              ),
        load: (page) async {
          final json = await widget.session.api
              .get('/api/v1/me/points?page=$page') as Map<String, dynamic>;
          if (mounted) setState(() => _summary = json);
          return pageOf(json);
        },
        itemBuilder: (context, row) {
          final delta = (row['delta'] as num?)?.toInt() ?? 0;
          return ListTile(
            dense: true,
            title: Text('${row['description'] ?? row['type'] ?? ''}'),
            subtitle: Text(
                '${row['time'] ?? ''}${row['board'] == null ? '' : ' · ${row['board']}'}'),
            trailing: Text(
              '${delta > 0 ? '+' : ''}$delta',
              style: theme.textTheme.titleSmall?.copyWith(
                  color: delta < 0
                      ? theme.colorScheme.error
                      : theme.colorScheme.primary),
            ),
          );
        },
      ),
    );
  }
}

/// 포인트 정책(웹의 포인트 정책 화면과 같은 내용).
class PointPolicyScreen extends StatelessWidget {
  const PointPolicyScreen({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('포인트 정책')),
      body: FutureBuilder<dynamic>(
        future: session.api.get('/api/v1/points/policy'),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
                child: Padding(
              padding: const EdgeInsets.all(24),
              child: Text('${snap.error}', textAlign: TextAlign.center),
            ));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final sections = (((snap.data as Map)['sections'] as List?) ?? [])
              .cast<Map<String, dynamic>>();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final section in sections) ...[
                Text('${section['title'] ?? ''}',
                    style: theme.textTheme.titleMedium),
                const SizedBox(height: 4),
                for (final line in (section['lines'] as List?) ?? const [])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 2),
                    child: Text('· $line'),
                  ),
                for (final row in (section['rows'] as List?) ?? const [])
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${(row as Map)['name'] ?? ''}',
                            style: theme.textTheme.titleSmall),
                        Text(((row['items'] as List?) ?? const []).join(' · '),
                            style: theme.textTheme.bodySmall),
                      ],
                    ),
                  ),
                const SizedBox(height: 20),
              ],
            ],
          );
        },
      ),
    );
  }
}
