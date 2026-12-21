import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../auth/social_login.dart';
import 'find_account_screen.dart';
import 'register_screen.dart';

/// 로그인. 위쪽에 SNS 버튼(서버에서 켠 것만), 아래에 아이디·비밀번호.
///
/// SNS 로그인은 바깥 브라우저에서 하고, 끝나면 브라우저가 앱 주소(javaboard://auth)를
/// 열어 돌아옵니다. 가입이 필요하면 약관 동의도 그 브라우저 화면에서 합니다.
class LoginScreen extends StatefulWidget {
  const LoginScreen(
      {super.key, required this.session, this.links, this.openBrowser});

  final Session session;

  /// 브라우저가 연 앱 주소가 들어오는 곳(테스트에서 바꿈). 기본은 기기의 앱 링크.
  final Stream<Uri>? links;

  /// 주소를 바깥 브라우저로 여는 방법(테스트에서 바꿈).
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

  SocialChallenge? _challenge;
  StreamSubscription<Uri>? _links;

  Future<void> _social(SocialProvider provider) async {
    final challenge = _challenge = SocialChallenge();
    setState(() => _error = null);
    _links ??= (widget.links ?? AppLinks().uriLinkStream).listen(_returned);
    final uri = Uri.parse(widget.session.api.resolve(provider.startPath))
        .replace(queryParameters: {'challenge': challenge.challenge});
    final open = widget.openBrowser ??
        (Uri uri) => launchUrl(uri, mode: LaunchMode.externalApplication);
    try {
      if (!await open(uri) && mounted) {
        setState(() => _error = '브라우저를 열지 못했습니다.');
      }
    } catch (_) {
      if (mounted) setState(() => _error = '브라우저를 열지 못했습니다.');
    }
  }

  /// 브라우저에서 돌아왔을 때: 받은 코드를 토큰으로 바꿉니다.
  Future<void> _returned(Uri uri) async {
    final result = readSignInCallback(uri, widget.session.signInCallback);
    final challenge = _challenge;
    if (result == null || challenge == null || !mounted) return;
    _challenge = null;
    final code = result.code;
    if (code == null) {
      setState(() => _error = result.error == 'cancelled'
          ? 'SNS 로그인을 취소했습니다.'
          : 'SNS 로그인을 마치지 못했습니다. 다시 시도해 주세요.');
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.session.socialExchange(code, challenge.verifier);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _find(bool password) => Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) =>
              FindAccountScreen(session: widget.session, password: password)));

  @override
  void dispose() {
    _links?.cancel();
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.login(_username.text.trim(), _password.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('로그인')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          for (final provider in widget.session.socialProviders)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: OutlinedButton(
                onPressed: _busy ? null : () => _social(provider),
                child: Text('${provider.label}로 로그인'),
              ),
            ),
          if (widget.session.socialProviders.isNotEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 8),
              child: Row(children: [
                Expanded(child: Divider()),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12),
                  child: Text('또는'),
                ),
                Expanded(child: Divider()),
              ]),
            ),
          TextField(
            controller: _username,
            decoration: const InputDecoration(labelText: '아이디'),
            autofillHints: const [AutofillHints.username],
            textInputAction: TextInputAction.next,
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _password,
            decoration: InputDecoration(
              labelText: '비밀번호',
              suffixIcon: widget.session.passwordReveal
                  ? IconButton(
                      tooltip: _showPassword ? '비밀번호 숨기기' : '비밀번호 보기',
                      icon: Icon(_showPassword
                          ? Icons.visibility_off
                          : Icons.visibility),
                      onPressed: () =>
                          setState(() => _showPassword = !_showPassword),
                    )
                  : null,
            ),
            autofillHints: const [AutofillHints.password],
            obscureText: !(_showPassword && widget.session.passwordReveal),
            onSubmitted: (_) => _submit(),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: Text(_error!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error)),
            ),
          const SizedBox(height: 24),
          FilledButton(
            onPressed: _busy ? null : _submit,
            child: const Text('로그인'),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy
                ? null
                : () async {
                    final joined = await Navigator.of(context).push<bool>(
                        MaterialPageRoute(
                            builder: (_) =>
                                RegisterScreen(session: widget.session)));
                    if (joined == true && context.mounted) {
                      Navigator.of(context).pop(true);
                    }
                  },
            child: const Text('회원가입'),
          ),
          if (widget.session.accountRecovery)
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              TextButton(
                  onPressed: _busy ? null : () => _find(false),
                  child: const Text('아이디 찾기')),
              const Text('·'),
              TextButton(
                  onPressed: _busy ? null : () => _find(true),
                  child: const Text('비밀번호 찾기')),
            ]),
        ],
      ),
    );
  }
}
