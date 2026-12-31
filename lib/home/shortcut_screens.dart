import 'package:flutter/material.dart';

import '../attendance/attendance_screen.dart';
import '../auth/session.dart';
import '../board/favorite_boards.dart';
import '../minigame/games_screen.dart';
import '../point/rankings_screen.dart';

/// 내 게시판에 넣는 바로가기의 화면(서버가 부르는 이름 → 화면).
final Map<String, Widget Function(Session session)> shortcutScreens = {
  'attendance': (session) => AttendanceScreen(session: session),
  'ranking': (session) => RankingsScreen(session: session),
  ...miniGameScreens,
};

/// 이 앱이 열 수 있는 것인지. 모르는 바로가기(앱 업데이트 전)는 보이지 않습니다.
bool opensHere(MenuPick pick) =>
    pick.code != null || shortcutScreens.containsKey(pick.key);

/// 첫 화면의 탭에 든 바로가기. 탭에 이름이 있어 화면의 제목 줄은 뺍니다.
/// 미니 게임은 제목 줄에 게임 방법이 있어 그대로 둡니다.
class ShortcutTab extends StatelessWidget {
  const ShortcutTab({super.key, required this.session, required this.pick});

  final Session session;
  final MenuPick pick;

  @override
  Widget build(BuildContext context) {
    final screen = shortcutScreens[pick.key]!(session);
    if (miniGameScreens.containsKey(pick.key)) return screen;
    final theme = Theme.of(context);
    return Theme(
        data: theme.copyWith(
            appBarTheme: theme.appBarTheme.copyWith(toolbarHeight: 0)),
        child: screen);
  }
}
