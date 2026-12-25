import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../api/models.dart';
import '../auth/session.dart';
import '../auth/social_browser.dart';
import 'required_mark.dart';

/// 비밀번호가 없는 계정(SNS 가입)의 본인 확인: 연동한 SNS로 다시 로그인하거나 인증된 이메일로 받은
/// 코드를 넣습니다. 확인하면 티켓(10분, 한 번)을 [onTicket]으로 넘기고, 중요한 요청의 reauthTicket에
/// 넣습니다.
class OwnerCheck extends StatefulWidget {
  const OwnerCheck({
    super.key,
    required this.session,
    required this.onTicket,
    this.links,
    this.openBrowser,
  });

  final Session session;
  final void Function(String ticket) onTicket;

  /// 테스트에서 바꿉니다([SocialBrowser]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<OwnerCheck> createState() => _OwnerCheckState();
}

class _OwnerCheckState extends State<OwnerCheck> {
  final _code = TextEditingController();
  late final _browser = SocialBrowser(
    widget.session,
    links: widget.links,
    openBrowser: widget.openBrowser,
    onCode: (code, verifier) =>
        _confirm('/api/v1/me/reauth/sns', {'code': code, 'verifier': verifier}),
    // 이 회원에게 연동되지 않은 SNS 계정으로 로그인한 때.
    onSignup: (_, __) async => _tell('이 계정에 연동된 SNS로 다시 로그인하세요.'),
    onError: _tell,
  );

  /// 확인할 수 있는 방법.
  List<SocialProvider> _providers = const [];
  bool _email = false;
  bool _loading = true;
  bool _codeSent = false;
  String? _error;
  bool _busy = false;

  ApiClient get _api => widget.session.api;

  @override
  void initState() {
    super.initState();
    _run(() async {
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

  @override
  void dispose() {
    _browser.dispose();
    _code.dispose();
    super.dispose();
  }

  void _tell(String message) {
    if (mounted) setState(() => _error = message);
  }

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
    String? ticket;
    await _run(() async {
      final json = await _api.post(path, proof) as Map<String, dynamic>;
      ticket = json['reauthTicket'] as String?;
    });
    if (ticket != null && mounted) widget.onTicket(ticket!);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Text('본인 확인', style: theme.textTheme.titleMedium),
      const SizedBox(height: 8),
      ..._ways(theme),
      if (_error != null)
        Padding(
          padding: const EdgeInsets.only(top: 12),
          child:
              Text(_error!, style: TextStyle(color: theme.colorScheme.error)),
        ),
    ]);
  }

  List<Widget> _ways(ThemeData theme) {
    if (_loading) return const [];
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
}

/// 본인 확인을 마친 뒤 [OwnerCheck] 자리에 보이는 줄.
class OwnerChecked extends StatelessWidget {
  const OwnerChecked({super.key});

  @override
  Widget build(BuildContext context) => Row(children: [
        Icon(Icons.check_circle,
            size: 20, color: Theme.of(context).colorScheme.primary),
        const SizedBox(width: 8),
        const Expanded(child: Text('본인 확인을 마쳤습니다. 10분 안에 마쳐 주세요.')),
      ]);
}
