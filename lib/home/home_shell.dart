import 'dart:async';

import 'package:flutter/material.dart';

import '../analytics/screen_analytics.dart';
import '../auth/login_screen.dart';
import '../auth/session.dart';
import '../board/board_list_screen.dart';
import '../config.dart';
import '../member/my_profile_screen.dart';
import '../message/messages_screen.dart';
import '../notification/destination.dart';
import '../notification/notifications_screen.dart';
import '../notification/push_device.dart';
import '../widgets/toast.dart';
import 'home_data.dart';
import 'home_screen.dart';
import 'new_version_bar.dart';
import 'site_popups.dart';

/// 앱의 뼈대: 아래 메뉴(홈·게시판·알림·쪽지·내 정보)와 그 화면들. 아이콘만 보이고 길게 누르면 이름이 나옵니다.
/// 다른 탭에서 안드로이드의 뒤로 가기를 누르면 홈으로 갑니다(홈에서는 앱을 나감). 탭 안의 화면이 [PopScope]로
/// 뒤로 가기를 쓰고 있으면(쪽지 고르기를 끝냄) 그 화면이 먼저입니다.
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
  late final HomeData _data = HomeData(widget.session, onRenewed: _homeRenewed);
  late int _tab = widget.initialTab;

  /// 한 번 연 탭만 만듭니다(열지 않은 쪽지·내 정보는 서버에 묻지 않음).
  late final _opened = <int>{widget.initialTab};
  final _pages = List.generate(5, (_) => GlobalKey());

  /// 알림·쪽지·내 정보 탭을 다시 열거나 앱으로 돌아오면 울립니다. 그 화면이 새것을 받습니다.
  final _visits = {2: _Bell(), 3: _Bell(), 4: _Bell()};
  late final AppLifecycleListener _life;

  StreamSubscription<PushMessage>? _pushes;

  /// 아래 아이콘의 숫자(안 읽은 알림·쪽지).
  var _unread = (notifications: 0, messages: 0);

  /// 지금 보이는 글을 받은 때의 로그인 상태. 앱을 켜고 저장된 로그인을 확인하는 동안은 null.
  bool? _signedIn;

  @override
  void initState() {
    super.initState();
    widget.session.addListener(_sessionChanged);
    widget.session.edited.addListener(_edited);
    _sessionChanged();
    if (_tab == 0) _countHome();
    _life = AppLifecycleListener(onShow: _visit);
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      widget.session.push?.onOpened = _openPush;
      _pushes = widget.session.push?.arrived.listen(_tellPush);
      await widget.session.started;
      if (mounted) SitePopups.show(context, widget.session, home: true);
    });
  }

  @override
  void dispose() {
    widget.session.removeListener(_sessionChanged);
    widget.session.edited.removeListener(_edited);
    widget.session.push?.onOpened = null;
    _pushes?.cancel();
    _life.dispose();
    for (final bell in _visits.values) {
      bell.dispose();
    }
    super.dispose();
  }

  /// 앱을 켤 때 먼저 보인 지난번 글이 새 글로 바뀌었거나, 새 글을 받지 못했습니다.
  void _homeRenewed({required bool reached}) {
    if (!mounted) return;
    setState(() {});
    if (!reached) toast(context, '새 글을 받지 못해 지난번 글을 보여 드립니다.');
  }

  /// 로그인하거나 로그아웃하면 볼 수 있는 게시판과 글이 달라져 첫 화면과 게시판을 다시 받습니다.
  void _sessionChanged() {
    final session = widget.session;
    final before = _signedIn;
    // 앱을 켤 때는 처음부터 저장된 로그인으로 물었으므로 다시 받지 않습니다.
    _signedIn = session.restoring ? null : session.signedIn;
    if (before != null && _signedIn != null && before != _signedIn) {
      setState(() {
        _data.reload();
      });
    }
    _loadUnread();
  }

  /// 앱을 보고 있을 때 온 푸시는 폰이 보여 주지 않으므로 화면 아래에 잠깐 알립니다.
  void _tellPush(PushMessage message) {
    if (!mounted) return;
    _renew();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(
          [message.title, message.body].where((t) => t.isNotEmpty).join('\n'),
          maxLines: 3,
          overflow: TextOverflow.ellipsis),
      persist: false,
      action: SnackBarAction(label: '보기', onPressed: () => _openPush(message)),
    ));
  }

  /// 푸시를 누르면 알림 목록에서 누른 것과 같게: 읽음으로 바꾸고 그 글이나 쪽지를 엽니다.
  Future<void> _openPush(PushMessage message) async {
    final id = message.notificationId;
    if (id == null) return;
    try {
      await widget.session.started;
      final to = await widget.session.api.post('/api/v1/notifications/$id/open')
          as Map<String, dynamic>;
      if (!mounted) return;
      await openDestination(context, widget.session, to);
      if (mounted) _renew();
    } catch (e) {
      if (mounted) {
        toast(context, '$e');
      }
    }
  }

  /// 안 읽은 알림·쪽지 수. 로그인 상태가 바뀌거나 탭을 열 때 다시 셉니다. 보고 있는 알림·쪽지 탭의
  /// 수는 그 목록과 함께 오는 것을 씁니다.
  Future<void> _loadUnread() async {
    final session = widget.session;
    if (!session.signedIn) return _setUnread(notifications: 0, messages: 0);
    try {
      final json =
          await session.api.get('/api/v1/me/unread') as Map<String, dynamic>;
      if (!session.signedIn) return;
      _setUnread(
          notifications: _tab == 2 ? null : _count(json['notifications']),
          messages: _tab == 3 ? null : _count(json['messages']));
    } catch (_) {
      // 보이던 수를 그대로 둡니다.
    }
  }

  static int? _count(Object? json) => (json as num?)?.toInt();

  /// 모르는 수(null)는 보이던 그대로 두고, 바뀐 것이 있을 때만 다시 그립니다.
  void _setUnread({int? notifications, int? messages}) {
    final unread = (
      notifications: notifications ?? _unread.notifications,
      messages: messages ?? _unread.messages,
    );
    if (mounted && unread != _unread) setState(() => _unread = unread);
  }

  /// 목록과 함께 온 안 읽은 수. 줄었으면 쪽지와 그 쪽지의 알림처럼 함께 읽은 것이 있을 수 있어 다른 탭의
  /// 수도 다시 셉니다.
  void _listed({int? notifications, int? messages}) {
    final before = _unread;
    _setUnread(notifications: notifications, messages: messages);
    if (_unread.notifications < before.notifications ||
        _unread.messages < before.messages) {
      _loadUnread();
    }
  }

  /// 보고 있는 알림·쪽지 탭의 목록과 아래 숫자를 보던 자리 그대로 새로 받습니다.
  void _renew() {
    _visits[_tab]?.ring();
    _loadUnread();
  }

  /// 탭을 열거나 앱으로 돌아왔을 때. 홈과 게시판의 글은 받은 지 오래됐을 때만 새로 받습니다.
  Future<void> _visit() async {
    _renew();
    if (widget.session.emailAwaited != null) widget.session.renewEmailAwaited();
    await _renewPosts();
  }

  /// 글을 올리거나 지우고 이 화면으로 돌아오면 첫 화면의 글을 바로 새로 받습니다.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if ((ModalRoute.isCurrentOf(context) ?? true) && _data.outdated) {
      _renewPosts();
    }
  }

  /// 받아 둔 첫 화면 글이 오래됐으면 새로 받습니다.
  Future<void> _renewPosts() async {
    if (_tab < 2 && await _data.renew() && mounted) setState(() {});
  }

  /// 글을 고치고 돌아오면 첫 화면과 게시판 탭에도 새 제목이 보이게 합니다.
  Future<void> _edited() async {
    await _data.renewEdited();
    if (mounted) setState(() {});
  }

  Future<void> _reload() {
    final loaded = _data.reload();
    setState(() {});
    return loaded;
  }

  /// 지금 탭 안의 화면이 뒤로 가기를 쓰고 있는지. 같은 화면에 있는 [PopScope]는 모두 불리므로 따로 봅니다.
  bool _backInUse() {
    var inUse = false;
    void look(Element element) {
      if (element.widget case PopScope(canPop: false)) inUse = true;
      if (!inUse) element.visitChildElements(look);
    }

    _pages[_tab].currentContext?.visitChildElements(look);
    return inUse;
  }

  void _countHome() => widget.session.screens?.show(CountedScreen.home, '첫 화면');

  void _select(int tab) {
    if (tab == 0 && _tab != 0) _countHome();
    setState(() {
      _tab = tab;
      _opened.add(tab);
    });
    _visit();
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.session;
    final pages = <Widget>[
      HomeScreen(
          session: session,
          config: widget.config,
          data: _data,
          onReload: _reload,
          onShowBoards: () => _select(1)),
      BoardListScreen(session: session, data: _data, onReload: _reload),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? NotificationsScreen(
                key: ValueKey(session.nickname),
                session: session,
                visits: _visits[2],
                onUnread: (count) => _listed(notifications: count))
            : SignInPrompt(
                session: session,
                title: '알림',
                text: '로그인하면 내 글의 댓글 같은 알림을 볼 수 있어요.'),
      ),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? MessagesScreen(
                key: ValueKey(session.nickname),
                session: session,
                visits: _visits[3],
                onUnread: (count) => _listed(messages: count))
            : SignInPrompt(
                session: session, title: '쪽지', text: '로그인하면 쪽지를 볼 수 있어요.'),
      ),
      ListenableBuilder(
        listenable: session,
        builder: (context, _) => session.signedIn
            ? MyProfileScreen(
                key: ValueKey(session.nickname),
                session: session,
                visits: _visits[4])
            : SignInPrompt(
                session: session,
                title: '내 정보',
                text: '로그인하면 내 글·포인트·계정 정보를 볼 수 있어요.'),
      ),
    ];
    return PopScope(
      canPop: _tab == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_backInUse()) _select(0);
      },
      child: NewVersionBar(
          session: session,
          show: _tab == 0,
          child: Scaffold(
            body: IndexedStack(
              index: _tab,
              children: [
                for (var i = 0; i < pages.length; i++)
                  _opened.contains(i)
                      ? KeyedSubtree(key: _pages[i], child: pages[i])
                      : const SizedBox.shrink(),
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
                    _unread.notifications),
                _badged(Icons.mail_outline, Icons.mail, '쪽지', _unread.messages),
                const NavigationDestination(
                    icon: Icon(Icons.person_outline),
                    selectedIcon: Icon(Icons.person),
                    label: '내 정보',
                    tooltip: '내 정보'),
              ],
            ),
          )),
    );
  }
}

class _Bell extends ChangeNotifier {
  void ring() => notifyListeners();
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
        // 저장된 로그인을 확인하는 동안에는 로그인하라고 하지 않습니다.
        body: Center(
          child: session.restoring
              ? const CircularProgressIndicator()
              : Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Text(text, textAlign: TextAlign.center),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                              builder: (_) => LoginScreen(session: session))),
                      child: const Text('로그인'),
                    ),
                  ]),
                ),
        ),
      );
}
