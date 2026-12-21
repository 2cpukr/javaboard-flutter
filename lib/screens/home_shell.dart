import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../config.dart';
import '../widgets/favorite_boards.dart';
import '../widgets/site_popups.dart';
import 'board_list_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'messages_screen.dart';
import 'my_profile_screen.dart';
import 'notifications_screen.dart';

/// 첫 화면과 게시판 탭이 함께 쓰는 서버 값: 첫 화면 글(GET /api/v1/home)과 게시판 목록.
class HomeData {
  HomeData(this.session) {
    reload();
  }

  final Session session;
  late Future<Map<String, dynamic>?> home;
  late Future<List<BoardGroup>> boards;

  void reload() {
    home = _home();
    boards = _boards();
  }

  /// 못 불러와도 다른 칸은 그대로 보이게 null.
  Future<Map<String, dynamic>?> _home() async {
    try {
      return await session.api.get('/api/v1/home') as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  Future<List<BoardGroup>> _boards() async {
    final json = await session.api.get('/api/v1/boards') as List;
    return json.map((g) => BoardGroup.from(g as Map<String, dynamic>)).toList();
  }
}

/// 앱의 뼈대: 아래 메뉴(홈·게시판·알림·쪽지·내 정보)와 그 화면들. 아이콘만 보이고 길게 누르면 이름이 나옵니다.
class HomeShell extends StatefulWidget {
  const HomeShell({
    super.key,
    required this.session,
    this.config = const JavaboardConfig(),
    this.initialTab = 0,
  });

  final Session session;
  final JavaboardConfig config;

  /// 처음 열 탭(0 홈, 1 게시판, 2 알림, 3 쪽지, 4 내 정보).
  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late final HomeData _data = HomeData(widget.session);
  final _favorites = FavoriteBoards();
  late int _tab = widget.initialTab;

  /// 한 번 연 탭만 만듭니다(열지 않은 쪽지·내 정보는 서버에 묻지 않음).
  late final _opened = <int>{widget.initialTab};

  int _unreadMessages = 0;
  int _unreadNotifications = 0;

  @override
  void initState() {
    super.initState();
    _favorites.load();
    widget.session.addListener(_loadUnread);
    _loadUnread();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) SitePopups.show(context, widget.session, home: true);
    });
  }

  @override
  void dispose() {
    widget.session.removeListener(_loadUnread);
    _favorites.dispose();
    super.dispose();
  }

  /// 안 읽은 알림·쪽지 수(아래 아이콘의 숫자). 로그인 상태가 바뀌거나 탭을 열 때 다시 셉니다.
  Future<void> _loadUnread() async {
    var notifications = 0;
    var messages = 0;
    if (widget.session.signedIn) {
      Future<int> count(String path) async {
        try {
          final json =
              await widget.session.api.get(path) as Map<String, dynamic>;
          return (json['unread'] as num?)?.toInt() ?? 0;
        } catch (_) {
          return 0;
        }
      }

      [notifications, messages] = await Future.wait([
        count('/api/v1/notifications/unread-count'),
        count('/api/v1/messages/unread-count'),
      ]);
    }
    if (mounted &&
        (notifications != _unreadNotifications ||
            messages != _unreadMessages)) {
      setState(() {
        _unreadNotifications = notifications;
        _unreadMessages = messages;
      });
    }
  }

  void _reload() => setState(_data.reload);

  void _select(int tab) {
    setState(() {
      _tab = tab;
      _opened.add(tab);
    });
    _loadUnread();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final pages = <Widget>[
      HomeScreen(
          session: session,
          config: widget.config,
          data: _data,
          favorites: _favorites,
          onReload: _reload,
          onShowBoards: () => _select(1)),
      BoardListScreen(
          session: session,
          data: _data,
          favorites: _favorites,
          onReload: _reload),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? NotificationsScreen(
                key: ValueKey(session.nickname), session: session)
            : SignInPrompt(
                session: session,
                title: '알림',
                text: '로그인하면 내 글의 댓글 같은 알림을 볼 수 있어요.'),
      ),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? MessagesScreen(key: ValueKey(session.nickname), session: session)
            : SignInPrompt(
                session: session, title: '쪽지', text: '로그인하면 쪽지를 볼 수 있어요.'),
      ),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? MyProfileScreen(key: ValueKey(session.nickname), session: session)
            : SignInPrompt(
                session: session,
                title: '내 정보',
                text: '로그인하면 내 글·포인트·계정 정보를 볼 수 있어요.'),
      ),
    ];
    return Scaffold(
      body: IndexedStack(
        index: _tab,
        children: [
          for (var i = 0; i < pages.length; i++)
            _opened.contains(i) ? pages[i] : const SizedBox.shrink(),
        ],
      ),
      bottomNavigationBar: NavigationBar(
        height: 64,
        selectedIndex: _tab,
        labelBehavior: NavigationDestinationLabelBehavior.alwaysHide,
        onDestinationSelected: _select,
        destinations: [
          const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home),
              label: '홈',
              tooltip: '홈'),
          const NavigationDestination(
              icon: Icon(Icons.forum_outlined),
              selectedIcon: Icon(Icons.forum),
              label: '게시판',
              tooltip: '게시판'),
          _badged(Icons.notifications_outlined, Icons.notifications, '알림',
              _unreadNotifications),
          _badged(Icons.mail_outline, Icons.mail, '쪽지', _unreadMessages),
          const NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person),
              label: '내 정보',
              tooltip: '내 정보'),
        ],
      ),
    );
  }
}

/// 안 읽은 수를 붙인 아래 메뉴 아이콘.
NavigationDestination _badged(
        IconData icon, IconData selected, String label, int unread) =>
    NavigationDestination(
      icon: Badge(
        isLabelVisible: unread > 0,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: Icon(icon),
      ),
      selectedIcon: Icon(selected),
      label: label,
      tooltip: unread > 0 ? '$label (안 읽음 $unread)' : label,
    );

/// 로그인해야 쓰는 탭: 안내 한 줄과 로그인 버튼.
class SignInPrompt extends StatelessWidget {
  const SignInPrompt(
      {super.key,
      required this.session,
      required this.title,
      required this.text});

  final Session session;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: Text(title)),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Text(text, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => LoginScreen(session: session))),
                child: const Text('로그인'),
              ),
            ]),
          ),
        ),
      );
}
