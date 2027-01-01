import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/browser_trip.dart';
import '../auth/owner_check_screen.dart';
import '../auth/session.dart';
import '../auth/social_login.dart';
import '../widgets/open_failure.dart';
import '../widgets/required_mark.dart';
import '../widgets/shown_values.dart';
import '../widgets/submitting.dart';
import '../widgets/toast.dart';
import 'stored_text.dart';
import 'username_screen.dart';

/// 계정 정보: 닉네임·이메일·비밀번호 바꾸기, 이메일 인증, 서명, SNS 연동, 탈퇴.
///
/// 이메일·비밀번호·SNS 연동·탈퇴는 본인 확인을 거칩니다. 비밀번호가 있으면 비밀번호로, 없으면(SNS
/// 가입) [OwnerCheckScreen]에서 확인합니다. 고치지 않은 칸은 언제나 서버의 지금 값입니다([StoredText]).
class AccountScreen extends StatefulWidget {
  const AccountScreen(
      {super.key, required this.session, this.links, this.openBrowser});

  final Session session;

  /// 테스트에서 바꿉니다([BrowserTrip]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with WidgetsBindingObserver {
  final _nickname = StoredText();
  final _email = StoredText();
  final _newPassword = TextEditingController();
  final _newPasswordConfirm = TextEditingController();
  final _currentPassword = TextEditingController();
  final _signature = StoredText();
  Map<String, dynamic>? _view;
  int? _signatureMax;

  /// 서명을 저장할 때마다 늘립니다. 그 전에 물은 답은 옛 서명이라 버립니다.
  int _signatureSaves = 0;
  Object? _error;
  String? _formError;
  bool _busy = false;

  /// 비밀번호 없는 계정이 저장하려고 받아 둔 본인 확인 티켓. 칸이 틀려 거절되면 그대로 다시 씁니다.
  String? _ticket;

  /// SNS 연동은 바깥 브라우저에서 마치고 앱 주소로 돌아옵니다.
  late final _trip = BrowserTrip(widget.session,
      links: widget.links, openBrowser: widget.openBrowser);

  ApiClient get _api => widget.session.api;

  Map get _profile => (_view?['profile'] as Map?) ?? const {};
  bool get _hasPassword => _profile['hasPassword'] == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _trip.dispose();
    for (final c in [
      _nickname,
      _email,
      _newPassword,
      _newPasswordConfirm,
      _currentPassword,
      _signature
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  /// 앱으로 돌아오면 브라우저에서 마친 SNS 연동이나 PC에서 그사이 바꾼 값을 다시 불러옵니다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed || _view == null) return;
    _reload();
    if (_signatureMax != null) _loadSignature();
  }

  Future<void> _load() async {
    if (_error != null) setState(() => _error = null);
    try {
      final view = await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      await _loadSignature();
      if (mounted) _fill(view);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  /// 관리자가 서명을 켜지 않았으면 404: 서명 칸을 숨깁니다.
  Future<void> _loadSignature() async {
    final saves = _signatureSaves;
    try {
      final json =
          await _api.get('/api/v1/me/signature') as Map<String, dynamic>;
      if (!mounted || saves != _signatureSaves) return;
      _signature.renew(json['signature']);
      setState(() => _signatureMax = (json['maxLength'] as num?)?.toInt() ?? 0);
    } catch (_) {}
  }

  Future<void> _reload() async {
    final before = _view;
    try {
      final view = await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      // 그사이 저장했으면 늦게 온 옛 값이라 버립니다.
      if (mounted && identical(before, _view)) _fill(view);
    } catch (_) {}
  }

  /// 서버의 지금 값을 보입니다. [saved](방금 저장한 답)가 아니면 고치던 칸은 그대로 둡니다.
  void _fill(Map<String, dynamic> view, {bool saved = false}) {
    final profile = (view['profile'] as Map?) ?? const {};
    _nickname.renew(profile['nickname'], saved: saved);
    _email.renew(profile['email'], saved: saved);
    setState(() => _view = view);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      // 닉네임과 이메일이 함께 저장되므로, 고치지 않은 칸은 서버의 지금 값으로 보냅니다.
      final now = await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      final stored = (now['profile'] as Map?) ?? const {};
      final nickname = _nickname.latest(stored['nickname']).trim();
      final email = _email.latest(stored['email']).trim();
      if (mounted) _fill(now);
      final newEmail = email != '${stored['email'] ?? ''}';
      final sensitive = _newPassword.text.isNotEmpty || newEmail;
      if (!_hasPassword && sensitive && _ticket == null) {
        if (!mounted) return;
        _ticket = await _checkOwner(
            title: '본인 확인',
            text: '이메일을 바꾸거나 비밀번호를 정하려면 본인 확인이 필요합니다.',
            action: '저장');
        if (_ticket == null || !mounted) return;
      }
      final saved = await _api.put('/api/v1/me/profile', {
        'nickname': nickname,
        'email': email,
        if (_newPassword.text.isNotEmpty) ...{
          'newPassword': _newPassword.text,
          'newPasswordConfirm': _newPasswordConfirm.text,
        },
        if (_currentPassword.text.isNotEmpty)
          'currentPassword': _currentPassword.text,
        if (_ticket != null) 'reauthTicket': _ticket,
      }) as Map<String, dynamic>;
      _ticket = null;
      // 비밀번호를 바꾸면 이 기기의 새 토큰이 옵니다(다른 기기는 로그아웃).
      final tokens = saved['tokens'];
      if (tokens is Map<String, dynamic>) await _api.tokens.save(tokens);
      if (!mounted) return;
      _newPassword.clear();
      _newPasswordConfirm.clear();
      _currentPassword.clear();
      _fill(saved['profile'] as Map<String, dynamic>, saved: true);
      widget.session.updateMember({'nickname': _nickname.text.trim()});
      // 새 이메일을 인증할 때까지 글을 못 쓰게 될 수 있습니다.
      if (newEmail) widget.session.renewEmailAwaited();
      toast(context, '저장했습니다.');
    } catch (e) {
      // 칸 때문에 거절된 것이 아니면 확인한 지 오래된 것: 다음에 다시 확인합니다.
      if (e is ApiException && e.statusCode == 400 && e.fields.isEmpty) {
        _ticket = null;
      }
      if (mounted) setState(() => _formError = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _saveSignature() async {
    final signature = _signature.text;
    _signatureSaves++;
    await _api.put('/api/v1/me/signature', {'signature': signature});
    _signatureSaves++;
    _signature.renew(signature);
  }

  /// 짧은 요청 하나를 보내고 결과를 알립니다.
  Future<void> _run(Future<void> Function() request, String done) async {
    setState(() => _busy = true);
    try {
      await request();
      if (mounted) toast(context, done);
    } catch (e) {
      if (mounted) toast(context, '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _changeUsername() async {
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => UsernameScreen(
              session: widget.session,
              username: '${_profile['username'] ?? ''}',
              hasPassword: _hasPassword,
            )));
    if (changed != true || !mounted) return;
    toast(context, '아이디를 바꿨습니다.');
    await _reload();
  }

  Future<void> _link(Map<String, dynamic> social) async {
    final provider = '${social['provider']}';
    final linked = social['linked'] == true;
    // 연동된 SNS로는 바로 로그인되므로, 로그인된 폰을 잠깐 손에 넣은 사람이 바꾸지 못하게 본인인지 확인합니다.
    final owner = await _confirmOwner(
      title: linked ? '${social['label']} 연동 해제' : '${social['label']} 연동하기',
      text: linked
          ? '연동을 풀면 ${social['label']} 계정으로 로그인할 수 없습니다.'
          : '연동하면 ${social['label']} 계정으로도 로그인할 수 있습니다.',
      action: linked ? '연동 해제' : '연동하기',
    );
    if (owner == null || !mounted) return;
    if (linked) {
      await _run(() async {
        await _api.delete('/api/v1/me/social/$provider', owner);
        await _reload();
      }, '연동을 풀었습니다.');
    } else {
      await _run(() async {
        final json = await _api.post('/api/v1/me/social/$provider/link', owner)
            as Map<String, dynamic>;
        // 연동된 것은 앱으로 돌아올 때 다시 불러옵니다(didChangeAppLifecycleState).
        final opened = await _trip
            .open(Uri.parse(_api.resolve('${json['path']}')), (result) {
          if (mounted) toast(context, linkResultText(result));
        });
        if (!opened) throw browserNotOpened;
      }, '브라우저에서 연동을 마치고 돌아와 주세요.');
    }
  }

  /// 본인인지 확인하고 요청에 넣을 값(비밀번호나 본인 확인 티켓)을 돌려줍니다. 취소하면 null.
  Future<Map<String, String>?> _confirmOwner({
    required String title,
    required String text,
    required String action,
  }) async {
    if (_hasPassword) {
      final password =
          await _askPassword(title: title, text: text, action: action);
      return password == null ? null : {'password': password};
    }
    final ticket = await _checkOwner(title: title, text: text, action: action);
    return ticket == null ? null : {'reauthTicket': ticket};
  }

  Future<String?> _checkOwner({
    required String title,
    required String text,
    required String action,
  }) =>
      Navigator.of(context).push<String>(MaterialPageRoute(
        builder: (_) => OwnerCheckScreen(
          session: widget.session,
          title: title,
          text: text,
          action: action,
        ),
      ));

  /// 비밀번호를 한 번 더 묻습니다. 취소하면 null.
  Future<String?> _askPassword({
    required String title,
    required String text,
    required String action,
  }) async {
    final password = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(text),
            const SizedBox(height: 12),
            TextField(
              controller: password,
              obscureText: true,
              decoration: const InputDecoration(labelText: '비밀번호 확인'),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: const Text('취소')),
          FilledButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(action)),
        ],
      ),
    );
    return ok == true ? password.text : null;
  }

  Future<void> _withdraw() async {
    final owner = await _confirmOwner(
      title: '회원 탈퇴',
      text: '탈퇴하면 모든 기기에서 로그아웃되고, 되돌릴 수 없습니다. 쓴 글과 댓글은 남습니다.',
      action: '탈퇴하기',
    );
    if (owner == null || !mounted) return;
    try {
      await _api.delete('/api/v1/me', owner);
      await widget.session.forget();
      if (mounted) Navigator.of(context).popUntil((route) => route.isFirst);
    } catch (e) {
      if (mounted) toast(context, '$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final view = _view;
    final profile = _profile;
    final hasPassword = _hasPassword;
    final socials =
        ((view?['social'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return Scaffold(
      appBar: AppBar(title: const Text('계정 정보')),
      body: _error != null
          ? Center(child: OpenFailure(_error!, onRetry: _load))
          : view == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                        '아이디 ${profile['username'] ?? ''}   가입 ${noSeconds(profile['joinedAt'])}',
                        style: theme.textTheme.bodySmall),
                    if (profile['usernameChangeable'] == true)
                      Card(
                        margin: const EdgeInsets.only(top: 12),
                        child: ListTile(
                          leading: const Icon(Icons.badge_outlined),
                          title: const Text('아이디를 바꿀 수 있습니다.'),
                          subtitle: const Text('SNS 가입 뒤 한 번만 됩니다.'),
                          trailing: TextButton(
                            onPressed: _busy ? null : _changeUsername,
                            child: const Text('바꾸기'),
                          ),
                        ),
                      ),
                    if (view['emailVerificationPending'] == true)
                      Card(
                        margin: const EdgeInsets.only(top: 12),
                        child: ListTile(
                          leading: const Icon(Icons.mark_email_unread_outlined),
                          title: const Text('이메일 인증을 기다리고 있습니다.'),
                          subtitle: const Text('받은 메일의 주소를 눌러 인증해 주세요.'),
                          trailing: TextButton(
                            onPressed: _busy
                                ? null
                                : () => _run(widget.session.resendVerification,
                                    '인증 메일을 다시 보냈습니다.'),
                            child: const Text('다시 보내기'),
                          ),
                        ),
                      ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: _nickname,
                      decoration: InputDecoration(
                        label: const RequiredLabel('닉네임'),
                        helperText: profile['nicknameChangeableAt'] == null
                            ? null
                            : '${noSeconds(profile['nicknameChangeableAt'])}부터 바꿀 수 있습니다.',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _email,
                      keyboardType: TextInputType.emailAddress,
                      decoration:
                          const InputDecoration(label: RequiredLabel('이메일')),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _newPassword,
                      obscureText: true,
                      decoration: InputDecoration(
                          labelText: hasPassword
                              ? '새 비밀번호 (바꿀 때만)'
                              : '비밀번호 정하기 (정할 때만)',
                          helperMaxLines: 2,
                          helperText: hasPassword
                              ? null
                              : 'SNS로 가입해 비밀번호가 없습니다. 정하면 아이디로도 로그인할 수 있습니다.'),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _newPasswordConfirm,
                      obscureText: true,
                      decoration: InputDecoration(
                          labelText: hasPassword ? '새 비밀번호 확인' : '비밀번호 확인'),
                    ),
                    if (hasPassword) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _currentPassword,
                        obscureText: true,
                        decoration: const InputDecoration(
                            labelText: '현재 비밀번호',
                            helperText: '이메일이나 비밀번호를 바꿀 때 확인합니다.'),
                      ),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(
                            '이메일을 바꾸거나 비밀번호를 정할 때 SNS나 이메일로 본인 확인을 합니다.',
                            style: theme.textTheme.bodySmall),
                      ),
                    if (_formError != null) ErrorText(_formError!),
                    const RequiredNote(
                        padding: EdgeInsets.only(top: 16, bottom: 8)),
                    FilledButton(
                        onPressed: _busy ? null : _save,
                        child: const Text('저장')),
                    if (_signatureMax != null) ...[
                      const Divider(height: 40),
                      Text('서명', style: theme.textTheme.titleMedium),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _signature,
                        minLines: 2,
                        maxLines: 4,
                        maxLength: _signatureMax! > 0 ? _signatureMax : null,
                        decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            helperText: '내 글 아래에 보입니다. 비우면 보이지 않습니다.'),
                      ),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => _run(_saveSignature, '서명을 저장했습니다.'),
                          child: const Text('서명 저장'),
                        ),
                      ),
                    ],
                    if (socials.isNotEmpty) ...[
                      const Divider(height: 40),
                      Text('SNS 연동', style: theme.textTheme.titleMedium),
                      for (final social in socials)
                        ListTile(
                          contentPadding: EdgeInsets.zero,
                          title: Text('${social['label'] ?? ''}'),
                          subtitle: Text(social['linked'] == true
                              ? '연동됨   ${noSeconds(social['connectedAt'])}'
                              : '연동하지 않음'),
                          trailing: social['linked'] == true
                              ? TextButton(
                                  onPressed: _busy ? null : () => _link(social),
                                  child: const Text('연동 해제'))
                              : social['available'] == true
                                  ? OutlinedButton(
                                      onPressed:
                                          _busy ? null : () => _link(social),
                                      child: const Text('연동하기'))
                                  : null,
                        ),
                    ],
                    const Divider(height: 40),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy ? null : _withdraw,
                        child: const Text('회원 탈퇴'),
                      ),
                    ),
                  ],
                ),
    );
  }
}
