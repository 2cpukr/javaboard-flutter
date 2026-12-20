import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/member_name.dart';

/// 회원 순위: 지난주·지난달의 포인트, 게시글, 댓글 순위(동점은 같은 순위).
class RankingsScreen extends StatefulWidget {
  const RankingsScreen({super.key, required this.session});

  final Session session;

  @override
  State<RankingsScreen> createState() => _RankingsScreenState();
}

class _RankingsScreenState extends State<RankingsScreen> {
  String _period = 'week';
  late Future<dynamic> _ranking = _load();

  Future<dynamic> _load() =>
      widget.session.api.get('/api/v1/rankings?period=$_period');

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('회원 순위')),
      body: Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
          child: SizedBox(
            width: double.infinity,
            child: SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'week', label: Text('지난주')),
                ButtonSegment(value: 'month', label: Text('지난달')),
              ],
              selected: {_period},
              onSelectionChanged: (v) => setState(() {
                _period = v.first;
                _ranking = _load();
              }),
            ),
          ),
        ),
        Expanded(
          child: FutureBuilder<dynamic>(
            future: _ranking,
            builder: (context, snap) {
              if (snap.hasError) {
                return Center(
                    child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text('${snap.error}', textAlign: TextAlign.center),
                ));
              }
              if (snap.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              final json = snap.data as Map<String, dynamic>;
              final boards = ((json['boards'] as List?) ?? const [])
                  .cast<Map<String, dynamic>>();
              if (json['from'] == null) {
                return const Center(child: Text('아직 집계한 순위가 없습니다.'));
              }
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Text('${json['from']} ~ ${json['to']}',
                      style: theme.textTheme.bodySmall),
                  for (final board in boards) ...[
                    const SizedBox(height: 16),
                    Text('${board['label'] ?? ''}',
                        style: theme.textTheme.titleMedium),
                    if (((board['places'] as List?) ?? const []).isEmpty)
                      Text('순위가 없습니다.', style: theme.textTheme.bodySmall),
                    for (final place in ((board['places'] as List?) ?? const [])
                        .cast<Map<String, dynamic>>())
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(children: [
                          SizedBox(
                            width: 36,
                            child: Text('${place['rank']}',
                                style: theme.textTheme.titleSmall?.copyWith(
                                    color: (place['rank'] as num) <= 3
                                        ? theme.colorScheme.primary
                                        : null)),
                          ),
                          Expanded(
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: MemberName(
                                Author(
                                    name: '${place['name'] ?? ''}',
                                    key: place['key'] as String?,
                                    icon: place['icon'] as String?),
                                api: widget.session.api,
                                signedIn: widget.session.signedIn,
                                session: widget.session,
                              ),
                            ),
                          ),
                          Text('${place['score']}${board['unit'] ?? ''}'),
                        ]),
                      ),
                  ],
                ],
              );
            },
          ),
        ),
      ]),
    );
  }
}
