import 'package:flutter/material.dart';

import '../auth/session.dart';

/// 아래 메뉴의 지금 탭과 안 읽은 수. 앱의 뼈대([HomeShell])가 바꾸고, 뼈대 위에 열린 글 목록의 아래 메뉴도 이것을
/// 보고 탭을 옮깁니다.
class ShellTabs extends ChangeNotifier {
  int get tab => _tab;
  int _tab = 0;

  ({int notifications, int messages}) get unread => _unread;
  var _unread = (notifications: 0, messages: 0);

  /// 탭을 여는 일. 뼈대가 없으면 null이고, 그때는 아래 메뉴를 보이지 않습니다.
  ValueChanged<int>? get open => _open;
  ValueChanged<int>? _open;

  void attach(int tab, ValueChanged<int> open) {
    _tab = tab;
    _open = open;
  }

  /// 뼈대가 없어질 때. 그사이 새 뼈대가 붙었으면 그대로 둡니다.
  void detach(ValueChanged<int> open) {
    if (_open == open) _open = null;
  }

  void show({int? tab, ({int notifications, int messages})? unread}) {
    _tab = tab ?? _tab;
    _unread = unread ?? _unread;
    notifyListeners();
  }
}

/// 아래 메뉴: 홈, 게시판, 알림, 쪽지, 마이페이지. 뼈대와 글 목록에 있고, 글 보기는 댓글 칸이 그 자리에 있습니다.
class ShellBar extends StatelessWidget {
  const ShellBar({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final tabs = session.tabs;
    if (tabs.open == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    Color ink(Set<WidgetState> states) => states.contains(WidgetState.selected)
        ? colors.primary
        : colors.onSurfaceVariant;
    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
          border: Border(top: BorderSide(color: colors.outlineVariant))),
      child: NavigationBarTheme(
        data: NavigationBarThemeData(
          height: 60,
          elevation: 0,
          backgroundColor: colors.surface,
          indicatorColor: Colors.transparent,
          labelPadding: EdgeInsets.zero,
          iconTheme: WidgetStateProperty.resolveWith(
              (states) => IconThemeData(size: 24, color: ink(states))),
          labelTextStyle: WidgetStateProperty.resolveWith((states) =>
              theme.textTheme.labelMedium?.copyWith(
                  fontSize: 12,
                  letterSpacing: 0,
                  color: ink(states),
                  fontWeight: states.contains(WidgetState.selected)
                      ? FontWeight.w600
                      : FontWeight.w400)),
        ),
        child: ListenableBuilder(
          listenable: tabs,
          builder: (context, _) => NavigationBar(
            selectedIndex: tabs.tab,
            labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
            onDestinationSelected: (tab) {
              // 글 목록에서는 그 위의 화면을 닫고 뼈대로 돌아갑니다.
              Navigator.of(context).popUntil((route) => route.isFirst);
              tabs.open?.call(tab);
            },
            destinations: [
              _item(Icons.home_outlined, Icons.home, '홈'),
              _item(Icons.grid_view_outlined, Icons.grid_view, '게시판'),
              _item(Icons.notifications_outlined, Icons.notifications, '알림',
                  unread: tabs.unread.notifications),
              _item(Icons.mail_outline, Icons.mail, '쪽지',
                  unread: tabs.unread.messages),
              _item(Icons.person_outline, Icons.person, '마이페이지'),
            ],
          ),
        ),
      ),
    );
  }

  static Widget _item(IconData icon, IconData selected, String label,
      {int unread = 0}) {
    Widget badged(IconData icon) => Badge(
          isLabelVisible: unread > 0,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: Icon(icon),
        );
    return NavigationDestination(
      icon: badged(icon),
      selectedIcon: badged(selected),
      label: label,
      tooltip: unread > 0 ? '$label (안 읽음 $unread)' : label,
    );
  }
}
