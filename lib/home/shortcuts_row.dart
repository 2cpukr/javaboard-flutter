import 'package:flutter/material.dart';

import '../attendance/attendance_screen.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../member/my_activity_screen.dart';
import '../minigame/games_screen.dart';
import '../point/rankings_screen.dart';

/// 바로가기(게시판 탭 맨 위): 아이콘만, 길게 누르면 이름. 켜진 기능만 보입니다.
class ShortcutsRow extends StatelessWidget {
  const ShortcutsRow({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final items = <(IconData, String, WidgetBuilder)>[
            if (session.attendance)
              (
                Icons.event_available,
                '출석체크',
                (_) => AttendanceScreen(session: session)
              ),
            if (session.miniGames)
              (
                Icons.sports_esports_outlined,
                '미니 게임',
                (_) => GamesScreen(session: session)
              ),
            (
              Icons.leaderboard_outlined,
              '회원순위',
              (_) => session.remembered
                  ? RankingsScreen(session: session)
                  : LoginScreen(session: session)
            ),
            if (session.remembered)
              (
                Icons.bookmark_border,
                '스크랩',
                (_) => MyActivityScreen(session: session, initial: 2)
              ),
          ];
          return Padding(
            // 아이콘의 왼쪽 끝을 아래 글자와 맞춥니다.
            padding: const EdgeInsets.fromLTRB(5, 0, 12, 4),
            child: Row(children: [
              for (final (icon, label, open) in items)
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: IconButton(
                    tooltip: label,
                    iconSize: 26,
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                    icon: Icon(icon),
                    onPressed: () => Navigator.of(context)
                        .push(MaterialPageRoute(builder: open)),
                  ),
                ),
            ]),
          );
        },
      );
}
