import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import 'snail_screen.dart';

/// 앱이 화면을 가진 미니 게임(게임 열쇠 → 화면). 새 게임은 서버 API와 함께 여기에 한 줄 더합니다.
/// 서버에 켜져 있어도 이 앱이 모르는 게임(앱 업데이트 전)은 목록에 나오지 않습니다.
final Map<String, Widget Function(Session session)> miniGameScreens = {
  'snail': (session) => SnailScreen(session: session),
};

/// 미니 게임 목록: 관리자가 켠 게임 중 앱에 화면이 있는 것.
class GamesScreen extends StatefulWidget {
  const GamesScreen({super.key, required this.session});

  final Session session;

  @override
  State<GamesScreen> createState() => _GamesScreenState();
}

class _GamesScreenState extends State<GamesScreen> {
  late final Future<List<MiniGameInfo>> _games = _load();

  Future<List<MiniGameInfo>> _load() async {
    final json = await widget.session.api.get('/api/v1/games') as List;
    return json
        .map((g) => MiniGameInfo.from(g as Map<String, dynamic>))
        .where((g) => miniGameScreens.containsKey(g.key))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('미니 게임')),
      body: FutureBuilder<List<MiniGameInfo>>(
        future: _games,
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Text('게임을 불러오지 못했습니다.\n${snap.error}',
                    textAlign: TextAlign.center),
              ),
            );
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final games = snap.data!;
          if (games.isEmpty) {
            return const Center(child: Text('지금 할 수 있는 게임이 없습니다.'));
          }
          return ListView(
            children: [
              for (final game in games)
                ListTile(
                  leading: const Icon(Icons.sports_esports),
                  title: Text(game.name),
                  subtitle: Text(game.summary),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) =>
                          miniGameScreens[game.key]!(widget.session))),
                ),
            ],
          );
        },
      ),
    );
  }
}
