import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/feed_row.dart';
import '../widgets/member_name.dart';

/// 회원 순위: 지난주·지난달의 포인트, 게시글, 댓글 순위를 탭으로 나눠 봅니다(동점은 같은 순위).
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
              final json = snap.data as Map<String, dynamic>?;
              const waiting = Center(child: CircularProgressIndicator());
              if (json == null) return waiting;
              if (json['from'] == null) {
                return const Center(child: Text('아직 집계한 순위가 없습니다.'));
              }
              final boards = ((json['boards'] as List?) ?? const [])
                  .cast<Map<String, dynamic>>();
              final days = '${json['from']} ~ ${json['to']}';
              return DefaultTabController(
                length: boards.length,
                child: Column(children: [
                  TabBar(tabs: [
                    for (final board in boards)
                      Tab(text: '${board['label'] ?? ''}'),
                  ]),
                  Expanded(
                    // 기간을 바꾸는 동안에도 탭은 그대로 두어 보던 순위가 이어집니다.
                    child: snap.connectionState != ConnectionState.done
                        ? waiting
                        : TabBarView(children: [
                            for (final board in boards)
                              _places(theme, board, days),
                          ]),
                  ),
                ]),
              );
            },
          ),
        ),
      ]),
    );
  }

  Widget _places(ThemeData theme, Map<String, dynamic> board, String days) {
    final places =
        ((board['places'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return ListView(
        padding: const EdgeInsets.symmetric(vertical: 8),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
            child: Text(days, style: theme.textTheme.bodySmall),
          ),
          if (places.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Text('순위가 없습니다.', textAlign: TextAlign.center),
            ),
          for (final place in places)
            Container(
              // 내 줄은 옅은 바탕으로 찾기 쉽게.
              color: place['name'] == widget.session.nickname
                  ? ArticleTile.faintTone(context)
                  : null,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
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
        ]);
  }
}
