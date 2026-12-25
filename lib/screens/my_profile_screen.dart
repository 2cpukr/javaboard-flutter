import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/consent_tiles.dart';
import '../widgets/icon_editor.dart';
import '../widgets/push_switch.dart';
import 'account_screen.dart';
import 'ai_apps_screen.dart';
import 'blocks_screen.dart';
import 'my_reports_screen.dart';
import 'messages_screen.dart';
import 'my_activity_screen.dart';
import 'points_screen.dart';
import 'rankings_screen.dart';
import 'consents_screen.dart';
import 'sign_in_history_screen.dart';

/// 내 정보: 닉네임, 닉네임 아이콘 올리기·지우기, 프로필 글(공개 여부) 편집, 로그아웃.
/// 관리자가 프로필 기능을 끄면(/api/v1/me/bio 404) 프로필 칸을 숨깁니다.
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({super.key, required this.session});

  final Session session;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

class _MyProfileScreenState extends State<MyProfileScreen> {
  ApiClient get _api => widget.session.api;

  Map<String, dynamic>? _profile;
  List<MyConsent> _consents = const [];
  MyBio? _bio;
  bool _bioEnabled = true;

  /// 사이트가 AI 앱 연결을 쓰는지. 아직 모르면 null.
  bool? _ai;
  final _content = TextEditingController();
  bool _open = false;
  bool _saving = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _content.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final profile =
          await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      MyBio? bio;
      var enabled = true;
      try {
        bio = MyBio.from(
            await _api.get('/api/v1/me/bio') as Map<String, dynamic>);
      } on ApiException catch (e) {
        if (!e.notFound) rethrow;
        enabled = false;
      }
      final ai = _ai ?? await AiAppsScreen.available(_api);
      if (!mounted) return;
      setState(() {
        _ai = ai;
        _profile = profile['profile'] as Map<String, dynamic>?;
        _consents = ((profile['consents'] as List?) ?? const [])
            .map((c) => MyConsent.from(c as Map<String, dynamic>))
            .toList();
        _bio = bio;
        _bioEnabled = enabled;
        if (bio != null) {
          _content.text = bio.content;
          _open = bio.open;
        }
        _error = null;
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      final saved = MyBio.from(await _api.put('/api/v1/me/bio', {
        'content': _content.text,
        'open': _open,
      }) as Map<String, dynamic>);
      if (!mounted) return;
      setState(() {
        _bio = saved;
        _content.text = saved.content;
        _open = saved.open;
      });
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('프로필을 저장했습니다.')));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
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
    final profile = _profile;
    return Scaffold(
      appBar: AppBar(title: const Text('내 정보'), actions: [
        Padding(
          padding: const EdgeInsets.only(right: 8),
          child: TextButton(onPressed: _logout, child: const Text('로그아웃')),
        ),
      ]),
      body: _error != null
          ? Center(child: Text('$_error'))
          : profile == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    Text('닉네임', style: theme.textTheme.labelMedium),
                    const SizedBox(height: 4),
                    Text((profile['nickname'] as String?) ?? '',
                        style: theme.textTheme.titleMedium),
                    IconEditor(
                      api: _api,
                      nickname: (profile['nickname'] as String?) ?? '',
                    ),
                    const SizedBox(height: 8),
                    for (final (icon, label, open)
                        in <(IconData, String, WidgetBuilder)>[
                      (
                        Icons.manage_accounts_outlined,
                        '계정 정보',
                        (_) => AccountScreen(session: widget.session)
                      ),
                      (
                        Icons.mail_outline,
                        '쪽지',
                        (_) => MessagesScreen(session: widget.session)
                      ),
                      (
                        Icons.article_outlined,
                        '내 글·댓글·스크랩',
                        (_) => MyActivityScreen(session: widget.session)
                      ),
                      (
                        Icons.toll_outlined,
                        '포인트',
                        (_) => PointsScreen(session: widget.session)
                      ),
                      (
                        Icons.emoji_events_outlined,
                        '회원 순위',
                        (_) => RankingsScreen(session: widget.session)
                      ),
                      (
                        Icons.block,
                        '차단한 회원',
                        (_) => BlocksScreen(session: widget.session)
                      ),
                      (
                        Icons.flag_outlined,
                        '신고 내역',
                        (_) => MyReportsScreen(session: widget.session)
                      ),
                      if (_ai == true)
                        (
                          Icons.smart_toy_outlined,
                          'AI 앱 연결',
                          (_) => AiAppsScreen(api: _api)
                        ),
                    ])
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(icon),
                        title: Text(label),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context)
                              .push(MaterialPageRoute(builder: open));
                          _load();
                        },
                      ),
                    if (widget.session.push case final push?)
                      PushSwitch(push: push),
                    if (_bioEnabled && _bio != null) ...[
                      const Divider(height: 40),
                      Text('프로필', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _content,
                        maxLength: _bio!.maxLength,
                        minLines: 3,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          hintText: '나를 소개하는 글을 적어 주세요. 주소는 링크로 보입니다.',
                          border: OutlineInputBorder(),
                        ),
                      ),
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('다른 회원에게 공개'),
                        subtitle: const Text('공개하면 내 글 아래와 닉네임 프로필 보기에 나옵니다.'),
                        value: _open,
                        onChanged: (v) => setState(() => _open = v),
                      ),
                      const SizedBox(height: 8),
                      FilledButton(
                        onPressed: _saving ? null : _save,
                        child: const Text('프로필 저장'),
                      ),
                    ],
                    if (_consents.isNotEmpty) ...[
                      const Divider(height: 40),
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('선택 동의'),
                        subtitle: Text(_consents
                            .map((c) =>
                                '${c.title}: ${c.agreed ? '동의함' : '동의 안 함'}')
                            .join(', ')),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () async {
                          await Navigator.of(context).push(MaterialPageRoute(
                              builder: (_) => ConsentsScreen(
                                  session: widget.session,
                                  consents: _consents)));
                          _load();
                        },
                      ),
                    ],
                    RecentSignIns(api: _api),
                    const Divider(height: 40),
                    Wrap(alignment: WrapAlignment.center, children: [
                      for (final (label, url) in [
                        ('이용약관', widget.session.termsUrl),
                        ('개인정보처리방침', widget.session.privacyUrl),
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
