import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';
import '../auth/social_browser.dart';
import '../widgets/required_mark.dart';

/// 아이디 바꾸기: SNS로 가입할 때 자동으로 만들어진 아이디를 한 번 바꿉니다. 웹처럼 본인 확인이
/// 필요합니다. 비밀번호가 있으면 비밀번호로, 없으면 연동한 SNS로 다시 로그인하거나 인증된 이메일로
/// 받은 코드로 확인합니다. 바꾸면 true로 닫힙니다.
class UsernameScreen extends StatefulWidget {
  const UsernameScreen({
    super.key,
    required this.session,
    required this.username,
    required this.hasPassword,
    this.links,
    this.openBrowser,
  });

  final Session session;

  /// 지금 아이디.
  final String username;
  final bool hasPassword;

  /// 테스트에서 바꿉니다([SocialBrowser]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends State<UsernameScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  final _code = TextEditingController();
  late final _browser = SocialBrowser(
    widget.session,
    links: widget.links,
    openBrowser: widget.openBrowser,
    onCode: (code, verifier) =>
        _confirm('/api/v1/me/reauth/sns', {'code': code, 'verifier': verifier}),
    onError: (message) {
      if (mounted) setState(() => _error = message);
    },
  );

  /// 확인할 수 있는 방법(비밀번호가 없는 계정만).
  List<SocialProvider> _providers = const [];
  bool _email = false;
  bool _loading = false;
  bool _codeSent = false;

  /// 본인 확인을 마치고 받은 티켓(10분, 한 번). 아이디가 거절되면 그대로 다시 씁니다.
  String? _ticket;
  String? _error;
  bool _busy = false;

  ApiClient get _api => widget.session.api;

  bool get _confirmed => widget.hasPassword || _ticket != null;

  @override
  void initState() {
    super.initState();
    if (!widget.hasPassword) _loadOptions();
  }

  @override
  void dispose() {
    _browser.dispose();
    _username.dispose();
    _password.dispose();
    _code.dispose();
    super.dispose();
  }

  Future<void> _loadOptions() async {
    _loading = true;
    await _run(() async {
      final options =
          await _api.get('/api/v1/me/reauth') as Map<String, dynamic>;
      final ids = (options['providers'] as List?) ?? const [];
      _providers = widget.session.socialProviders
          .where((p) => ids.contains(p.id))
          .toList();
      _email = options['email'] == true;
      _loading = false;
    });
  }

  /// 요청 하나를 보내고, 실패하면 이유를 버튼 위에 보여 줍니다.
  Future<void> _run(Future<void> Function() request) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await request();
    } catch (e) {
      _error = '$e';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendCode() => _run(() async {
        await _api.post('/api/v1/me/reauth/email');
        _codeSent = true;
      });

  /// SNS나 이메일 코드로 확인하고 티켓을 받습니다.
  Future<void> _confirm(String path, Map<String, dynamic> proof) async {
    if (!mounted) return;
    await _run(() async {
      final json = await _api.post(path, proof) as Map<String, dynamic>;
      _ticket = json['reauthTicket'] as String?;
    });
  }

  Future<void> _save() => _run(() async {
        try {
          final view = await _api.put('/api/v1/me/username', {
            'username': _username.text.trim(),
            if (widget.hasPassword)
              'password': _password.text
            else
              'reauthTicket': _ticket,
          }) as Map<String, dynamic>;
          final profile = (view['profile'] as Map?) ?? const {};
          widget.session.updateMember({'username': profile['username']});
          if (mounted) Navigator.of(context).pop(true);
        } on ApiException catch (e) {
          // 아이디 때문이 아니면 확인한 지 오래된 것: 다시 확인하게 합니다.
          if (e.statusCode == 400 && !e.fields.contains('username')) {
            _ticket = null;
          }
          rethrow;
        }
      });

  /// 비밀번호가 없는 계정의 본인 확인: SNS 버튼과 이메일 코드.
  List<Widget> _confirmation(ThemeData theme) {
    if (_loading) return const [];
    if (_ticket != null) {
      return [
        Row(children: [
          Icon(Icons.check_circle, size: 20, color: theme.colorScheme.primary),
          const SizedBox(width: 8),
          const Expanded(child: Text('본인 확인을 마쳤습니다. 10분 안에 바꿔 주세요.')),
        ]),
      ];
    }
    if (_providers.isEmpty && !_email) {
      return const [
        Text('연동된 SNS도, 인증된 이메일도 없어 본인 확인을 할 수 없습니다. 관리자에게 문의하세요.'),
      ];
    }
    return [
      Text('비밀번호가 없는 계정입니다. 아래 방법 하나로 확인해 주세요.',
          style: theme.textTheme.bodySmall),
      const SizedBox(height: 8),
      for (final provider in _providers)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: OutlinedButton(
            onPressed: _busy ? null : () => _browser.open(provider),
            child: Text('${provider.label}로 확인'),
          ),
        ),
      if (_email)
        OutlinedButton(
          onPressed: _busy ? null : _sendCode,
          child: Text(_codeSent ? '확인 코드 다시 보내기' : '이메일로 확인 코드 보내기'),
        ),
      if (_codeSent)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Row(children: [
            Expanded(
              child: TextField(
                controller: _code,
                autocorrect: false,
                decoration: const InputDecoration(
                    label: RequiredLabel('확인 코드 8자'),
                    helperText: '인증된 이메일로 보냈습니다. 10분 안에 넣어 주세요.'),
              ),
            ),
            const SizedBox(width: 12),
            FilledButton.tonal(
              onPressed: _busy
                  ? null
                  : () => _confirm('/api/v1/me/reauth/email/confirm',
                      {'code': _code.text.trim()}),
              child: const Text('확인'),
            ),
          ]),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('아이디 바꾸기')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('SNS로 가입할 때 자동으로 만들어진 아이디입니다. 원하는 아이디로 한 번 바꿀 수 있습니다.'),
          const SizedBox(height: 12),
          Text('지금 아이디 ${widget.username}', style: theme.textTheme.bodySmall),
          const SizedBox(height: 8),
          TextField(
            controller: _username,
            autocorrect: false,
            enableSuggestions: false,
            decoration: const InputDecoration(
                label: RequiredLabel('새 아이디'),
                helperText: '영문 소문자·숫자·점·밑줄·하이픈, 4~50자'),
          ),
          if (widget.hasPassword) ...[
            const SizedBox(height: 12),
            TextField(
              controller: _password,
              obscureText: true,
              decoration: const InputDecoration(
                  label: RequiredLabel('현재 비밀번호'),
                  helperText: '본인 확인을 위해 현재 비밀번호를 입력하세요.'),
            ),
          ] else ...[
            const SizedBox(height: 24),
            Text('본인 확인', style: theme.textTheme.titleMedium),
            const SizedBox(height: 8),
            ..._confirmation(theme),
          ],
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: TextStyle(color: theme.colorScheme.error)),
            ),
          const RequiredNote(padding: EdgeInsets.only(top: 16, bottom: 8)),
          FilledButton(
            onPressed: _busy || !_confirmed ? null : _save,
            child: const Text('아이디 바꾸기'),
          ),
        ],
      ),
    );
  }
}
