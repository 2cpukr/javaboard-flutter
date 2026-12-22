import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import '../widgets/article_body.dart';
import '../widgets/paged_list.dart';
import '../widgets/required_mark.dart';
import 'username_screen.dart';

/// 계정 정보: 닉네임·이메일·비밀번호 바꾸기, 이메일 인증, 서명, SNS 연동, 탈퇴.
class AccountScreen extends StatefulWidget {
  const AccountScreen({super.key, required this.session});

  final Session session;

  @override
  State<AccountScreen> createState() => _AccountScreenState();
}

class _AccountScreenState extends State<AccountScreen>
    with WidgetsBindingObserver {
  final _nickname = TextEditingController();
  final _email = TextEditingController();
  final _newPassword = TextEditingController();
  final _newPasswordConfirm = TextEditingController();
  final _currentPassword = TextEditingController();
  final _signature = TextEditingController();
  Map<String, dynamic>? _view;
  int? _signatureMax;
  Object? _error;
  String? _formError;
  bool _busy = false;

  ApiClient get _api => widget.session.api;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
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

  /// 브라우저에서 SNS 연동을 마치고 앱으로 돌아오면 연동 상태를 다시 불러옵니다.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && _view != null) _reload();
  }

  Future<void> _load() async {
    try {
      final view = await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      int? signatureMax;
      try {
        // 관리자가 서명을 켜지 않았으면 404: 서명 칸을 숨깁니다.
        final signature =
            await _api.get('/api/v1/me/signature') as Map<String, dynamic>;
        _signature.text = (signature['signature'] as String?) ?? '';
        signatureMax = (signature['maxLength'] as num?)?.toInt() ?? 0;
      } catch (_) {}
      if (!mounted) return;
      _fill(view);
      setState(() => _signatureMax = signatureMax);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _reload() async {
    try {
      final view = await _api.get('/api/v1/me/profile') as Map<String, dynamic>;
      if (mounted) setState(() => _view = view);
    } catch (_) {}
  }

  void _fill(Map<String, dynamic> view) {
    final profile = (view['profile'] as Map?) ?? const {};
    _nickname.text = '${profile['nickname'] ?? ''}';
    _email.text = '${profile['email'] ?? ''}';
    setState(() => _view = view);
  }

  Future<void> _save() async {
    setState(() {
      _busy = true;
      _formError = null;
    });
    try {
      final saved = await _api.put('/api/v1/me/profile', {
        'nickname': _nickname.text.trim(),
        'email': _email.text.trim(),
        if (_newPassword.text.isNotEmpty) ...{
          'newPassword': _newPassword.text,
          'newPasswordConfirm': _newPasswordConfirm.text,
        },
        if (_currentPassword.text.isNotEmpty)
          'currentPassword': _currentPassword.text,
      }) as Map<String, dynamic>;
      // 비밀번호를 바꾸면 이 기기의 새 토큰이 옵니다(다른 기기는 로그아웃).
      final tokens = saved['tokens'];
      if (tokens is Map<String, dynamic>) await _api.tokens.save(tokens);
      if (!mounted) return;
      _newPassword.clear();
      _newPasswordConfirm.clear();
      _currentPassword.clear();
      _fill(saved['profile'] as Map<String, dynamic>);
      widget.session.updateMember({'nickname': _nickname.text.trim()});
      toast(context, '저장했습니다.');
    } catch (e) {
      if (mounted) setState(() => _formError = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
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
    final profile = (_view?['profile'] as Map?) ?? const {};
    final changed = await Navigator.of(context).push<bool>(MaterialPageRoute(
        builder: (_) => UsernameScreen(
              session: widget.session,
              username: '${profile['username'] ?? ''}',
              hasPassword: profile['hasPassword'] == true,
            )));
    if (changed != true || !mounted) return;
    toast(context, '아이디를 바꿨습니다.');
    await _reload();
  }

  Future<void> _link(Map<String, dynamic> social) async {
    final provider = '${social['provider']}';
    final linked = social['linked'] == true;
    // 연동된 SNS로는 바로 로그인되므로, 로그인된 폰을 잠깐 손에 넣은 사람이 바꾸지 못하게 비밀번호를 묻습니다.
    final password = await _askPassword(
      title: linked ? '${social['label']} 연동 풀기' : '${social['label']} 연동하기',
      text: linked
          ? '연동을 풀면 ${social['label']} 계정으로 로그인할 수 없습니다.'
          : '연동하면 ${social['label']} 계정으로도 로그인할 수 있습니다.',
      action: linked ? '연동 풀기' : '연동하기',
    );
    if (password == null || !mounted) return;
    if (linked) {
      await _run(() async {
        await _api
            .delete('/api/v1/me/social/$provider', {'password': password});
        await _reload();
      }, '연동을 풀었습니다.');
    } else {
      await _run(() async {
        final json = await _api.post(
                '/api/v1/me/social/$provider/link', {'password': password})
            as Map<String, dynamic>;
        await openLink(_api, '${json['path']}');
      }, '브라우저에서 연동을 마치고 돌아와 주세요.');
    }
  }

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
    final password = await _askPassword(
      title: '회원 탈퇴',
      text: '탈퇴하면 모든 기기에서 로그아웃되고, 되돌릴 수 없습니다. 쓴 글과 댓글은 남습니다.',
      action: '탈퇴하기',
    );
    if (password == null || !mounted) return;
    try {
      await _api.delete('/api/v1/me', {'password': password});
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
    final profile = (view?['profile'] as Map?) ?? const {};
    final hasPassword = profile['hasPassword'] == true;
    final socials =
        ((view?['social'] as List?) ?? const []).cast<Map<String, dynamic>>();
    return Scaffold(
      appBar: AppBar(title: const Text('계정 정보')),
      body: _error != null
          ? Center(child: Text('$_error'))
          : view == null
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Text(
                        '아이디 ${profile['username'] ?? ''} · 가입 ${profile['joinedAt'] ?? ''}',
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
                                : () => _run(
                                    () => _api
                                        .post('/api/v1/me/email-verification'),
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
                            : '${profile['nicknameChangeableAt']}부터 바꿀 수 있습니다.',
                      ),
                    ),
                    if (hasPassword) ...[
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
                        decoration:
                            const InputDecoration(labelText: '새 비밀번호 (바꿀 때만)'),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _newPasswordConfirm,
                        obscureText: true,
                        decoration:
                            const InputDecoration(labelText: '새 비밀번호 확인'),
                      ),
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
                            'SNS로 가입해 비밀번호가 없는 계정입니다. 이메일 바꾸기, 비밀번호 정하기, SNS 연동, 탈퇴는 웹의 내 정보에서 해 주세요.',
                            style: theme.textTheme.bodySmall),
                      ),
                    if (_formError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_formError!,
                            style: TextStyle(color: theme.colorScheme.error)),
                      ),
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
                              : () => _run(
                                  () => _api.put('/api/v1/me/signature',
                                      {'signature': _signature.text}),
                                  '서명을 저장했습니다.'),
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
                              ? '연동됨 · ${social['connectedAt'] ?? ''}'
                              : '연동하지 않음'),
                          trailing: !hasPassword
                              ? null
                              : social['linked'] == true
                                  ? TextButton(
                                      onPressed:
                                          _busy ? null : () => _link(social),
                                      child: const Text('연동 풀기'))
                                  : social['available'] == true
                                      ? OutlinedButton(
                                          onPressed: _busy
                                              ? null
                                              : () => _link(social),
                                          child: const Text('연동하기'))
                                      : null,
                        ),
                    ],
                    if (hasPassword) ...[
                      const Divider(height: 40),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: TextButton(
                          onPressed: _busy ? null : _withdraw,
                          style: TextButton.styleFrom(
                              foregroundColor: theme.colorScheme.error),
                          child: const Text('회원 탈퇴'),
                        ),
                      ),
                    ],
                  ],
                ),
    );
  }
}
