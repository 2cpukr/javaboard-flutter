import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/email_awaited.dart';
import '../auth/session.dart';
import '../board/my_boards_screen.dart';
import '../notification/notification_settings_screen.dart';
import '../point/points_screen.dart';
import '../point/rankings_screen.dart';
import '../report/my_reports_screen.dart';
import '../widgets/open_failure.dart';
import 'account_screen.dart';
import 'ai_apps_screen.dart';
import 'bio_screen.dart';
import 'blocks_screen.dart';
import 'consent_tiles.dart';
import 'consents_screen.dart';
import 'member_models.dart';
import 'my_activity_screen.dart';
import 'sign_in_history_screen.dart';

/// 마이페이지: 닉네임과 내 화면들로 가는 메뉴 한 화면. 고치는 칸과 긴 목록은 저마다 제 화면에 둡니다.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key, required this.session, this.visits});

  final Session session;

  /// 이 탭을 다시 열거나 앱으로 돌아오면 울립니다. 받지 못한 것이 있으면 다시 받고, 푸시를 켰는지는 늘 다시 봅니다.
  final Listenable? visits;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  ApiClient get _api => widget.session.api;

  Map<String, dynamic>? _profile;
  List<MyConsent> _consents = const [];

  /// 사이트가 자기소개나 닉네임 아이콘을 쓰는지, AI 앱 연결을 쓰는지. 아직 모르면 null.
  bool? _shown;
  bool? _ai;
  Object? _error;

  @override
  void initState() {
    super.initState();
    widget.visits?.addListener(_visited);
    widget.session.push?.renew();
    _load();
  }

  @override
  void dispose() {
    widget.visits?.removeListener(_visited);
    super.dispose();
  }

  void _visited() {
    widget.session.push?.renew();
    if (_error != null) _load();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final [profile, shown, ai] = await Future.wait<Object?>([
        _api.get('/api/v1/me/profile'),
        _shown == null ? BioScreen.available(_api) : Future.value(_shown),
        _ai == null ? AiAppsScreen.available(_api) : Future.value(_ai),
      ]);
      if (!mounted) return;
      final json = profile! as Map<String, dynamic>;
      setState(() {
        _shown = shown as bool?;
        _ai = ai as bool?;
        _profile = json['profile'] as Map<String, dynamic>?;
        _consents = MyConsent.listFrom(json);
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _logout() async {
    await widget.session.logout();
    // 아래 메뉴의 탭이면 로그인 안내로 바뀌고, 따로 연 화면이면 닫습니다.
    if (mounted && Navigator.of(context).canPop()) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = widget.session;
    final profile = _profile;
    final nickname = (profile?['nickname'] as String?) ?? '';
    return Scaffold(
      appBar: AppBar(title: const Text('마이페이지'), actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton(onPressed: _logout, child: const Text('로그아웃')),
        ),
      ]),
      body: profile == null
          ? LoadingBody(error: _error, onRetry: _load)
          : ListView(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              children: [
                EmailAwaitedCard(session: session),
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(nickname, style: theme.textTheme.titleMedium),
                ),
                for (final (icon, label, open)
                    in <(IconData, String, WidgetBuilder)>[
                  (
                    Icons.star_border,
                    '내 게시판',
                    (_) => MyBoardsScreen(session: session)
                  ),
                  (
                    Icons.article_outlined,
                    '내 글·댓글·스크랩',
                    (_) => MyActivityScreen(session: session)
                  ),
                  (
                    Icons.toll_outlined,
                    '포인트',
                    (_) => PointsScreen(session: session)
                  ),
                  (
                    Icons.emoji_events_outlined,
                    '회원순위',
                    (_) => RankingsScreen(session: session)
                  ),
                  (
                    Icons.manage_accounts_outlined,
                    '계정 정보',
                    (_) => AccountScreen(session: session)
                  ),
                  if (_shown == true)
                    (
                      Icons.badge_outlined,
                      '자기소개·아이콘',
                      (_) => BioScreen(api: _api, nickname: nickname)
                    ),
                  (
                    Icons.devices_outlined,
                    '로그인 기록',
                    (_) => SignInHistoryScreen(api: _api)
                  ),
                  if (_ai == true)
                    (
                      Icons.smart_toy_outlined,
                      'AI',
                      (_) => AiAppsScreen(api: _api)
                    ),
                  (Icons.block, '차단', (_) => BlocksScreen(session: session)),
                  (
                    Icons.flag_outlined,
                    '신고',
                    (_) => MyReportsScreen(session: session)
                  ),
                  if (_consents.isNotEmpty)
                    (
                      Icons.check_box_outlined,
                      '선택 동의',
                      (_) =>
                          ConsentsScreen(session: session, consents: _consents)
                    ),
                ])
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    minTileHeight: 48,
                    leading: Icon(icon),
                    title: Text(label),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      await Navigator.of(context)
                          .push(MaterialPageRoute(builder: open));
                      _load();
                    },
                  ),
                if (session.push case final push?)
                  NotificationSettingsTile(api: _api, push: push),
                Wrap(alignment: WrapAlignment.center, children: [
                  for (final (label, url) in [
                    ('이용약관', session.termsUrl),
                    ('개인정보처리방침', session.privacyUrl),
                  ])
                    if (url != null)
                      TextButton(
                          onPressed: () => openPolicy(_api, url),
                          child: Text(label)),
                ]),
              ],
            ),
    );
  }
}
