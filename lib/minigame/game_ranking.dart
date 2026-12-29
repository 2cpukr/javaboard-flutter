import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../member/place_row.dart';
import '../widgets/shown_values.dart';

/// 게임 순위(GET /api/v1/games/{game}/ranking, 웹의 같은 상자): 오늘과 지난주를 버튼으로 바꿔 봅니다.
/// 점수는 딴 포인트에서 잃은 포인트를 뺀 값이라 마이너스일 수 있습니다.
class GameRanking extends StatefulWidget {
  const GameRanking({super.key, required this.ranking, required this.session});

  /// 서버가 준 `{today, lastWeek}`.
  final Map<String, dynamic> ranking;
  final Session session;

  @override
  State<GameRanking> createState() => _GameRankingState();
}

class _GameRankingState extends State<GameRanking> {
  bool _lastWeek = false;

  static String _score(num score) => '${score > 0 ? '+' : ''}${commas(score)}점';

  @override
  Widget build(BuildContext context) {
    final places =
        ((widget.ranking[_lastWeek ? 'lastWeek' : 'today'] as List?) ??
                const [])
            .cast<Map<String, dynamic>>();
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Expanded(
              child:
                  Text('게임 순위', style: Theme.of(context).textTheme.titleMedium),
            ),
            SegmentedButton<bool>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: false, label: Text('오늘')),
                ButtonSegment(value: true, label: Text('지난주')),
              ],
              selected: {_lastWeek},
              onSelectionChanged: (v) => setState(() => _lastWeek = v.first),
            ),
          ]),
          const SizedBox(height: 8),
          if (places.isEmpty)
            Text(_lastWeek ? '지난주에는 게임을 한 회원이 없어요.' : '오늘은 아직 게임을 한 회원이 없어요.'),
          for (final place in places)
            PlaceRow(place,
                score: _score(place['score'] as num),
                session: widget.session,
                padding: const EdgeInsets.symmetric(vertical: 4)),
        ]),
      ),
    );
  }
}
