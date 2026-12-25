import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/member_blocks.dart';
import '../widgets/no_seconds.dart';
import '../widgets/open_failure.dart';
import '../widgets/paged_list.dart';
import 'point_gift_screen.dart';

/// 내 포인트: 잔액, 곧 사라질 포인트, 내역(새것부터). 위 버튼으로 포인트 정책을 보고,
/// 포인트 선물하기가 켜졌으면 잔액 옆 버튼으로 선물합니다.
class PointsScreen extends StatefulWidget {
  const PointsScreen({super.key, required this.session});

  final Session session;

  @override
  State<PointsScreen> createState() => _PointsScreenState();
}

class _PointsScreenState extends State<PointsScreen> {
  Map<String, dynamic>? _summary;
  var _reloads = 0;

  Future<void> _gift() async {
    final given = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => PointGiftScreen(session: widget.session)));
    if (given == true && mounted) setState(() => _reloads++);
  }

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
        key: ValueKey(_reloads),
        emptyText: '포인트 내역이 없습니다.',
        header: summary == null
            ? null
            : Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('내 포인트', style: theme.textTheme.labelMedium),
                    Row(children: [
                      Expanded(
                        child: Text(
                            '${commas((summary['balance'] as num?) ?? 0)}점',
                            style: theme.textTheme.headlineMedium),
                      ),
                      if (widget.session.pointGift)
                        OutlinedButton.icon(
                          onPressed: _gift,
                          icon: const Icon(Icons.redeem_outlined),
                          label: const Text('선물하기'),
                        ),
                    ]),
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
                '${noSeconds(row['time'])}${row['board'] == null ? '' : ' · ${row['board']}'}'),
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
class PointPolicyScreen extends StatefulWidget {
  const PointPolicyScreen({super.key, required this.session});

  final Session session;

  @override
  State<PointPolicyScreen> createState() => _PointPolicyScreenState();
}

class _PointPolicyScreenState extends State<PointPolicyScreen> {
  late Future<dynamic> _policy = _load();

  Future<dynamic> _load() => widget.session.api.get('/api/v1/points/policy');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('포인트 정책')),
      body: FutureBuilder<dynamic>(
        future: _policy,
        builder: (context, snap) {
          if (!snap.hasData) {
            return LoadingBody.of(snap,
                onRetry: () => setState(() {
                      _policy = _load()..ignore();
                    }));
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
