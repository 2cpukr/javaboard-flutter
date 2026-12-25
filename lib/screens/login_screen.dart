import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../auth/session.dart';
import '../widgets/password_field.dart';
import '../widgets/social_sign_in.dart';
import 'find_account_screen.dart';
import 'register_screen.dart';

/// 로그인. 위쪽에 SNS 아이콘([SocialSignIn]), 아래에 아이디·비밀번호.
class LoginScreen extends StatefulWidget {
  const LoginScreen(
      {super.key, required this.session, this.links, this.openBrowser});

  final Session session;

  /// 테스트에서 바꿉니다([SocialSignIn]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  Future<void> _find(bool password) => Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) =>
              FindAccountScreen(session: widget.session, password: password)));

  @override
  void dispose() {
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
      TextInput.finishAutofillContext();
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
      // 보이지 않아도 [SocialSignIn]이 남아 있게(브라우저에서 돌아오는 것을 받음) 목록이 아닌 Column으로.
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SocialSignIn(
            session: widget.session,
            action: '로그인',
            busy: _busy,
            onBusy: (busy) => setState(() => _busy = busy),
            onSignedIn: () => Navigator.of(context).pop(true),
            links: widget.links,
            openBrowser: widget.openBrowser,
          ),
          AutofillGroup(
            onDisposeAction: AutofillContextAction.cancel,
            child: Column(children: [
              TextField(
                controller: _username,
                decoration: const InputDecoration(labelText: '아이디'),
                keyboardType: TextInputType.visiblePassword, // 영문 자판
                autocorrect: false,
                autofillHints: const [AutofillHints.username],
                textInputAction: TextInputAction.next,
              ),
              const SizedBox(height: 12),
              PasswordField(
                controller: _password,
                decoration: const InputDecoration(labelText: '비밀번호'),
                eye: widget.session.passwordReveal,
                onSubmitted: (_) => _submit(),
              ),
            ]),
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
                            builder: (_) => RegisterScreen(
                                session: widget.session,
                                links: widget.links,
                                openBrowser: widget.openBrowser)));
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
        ]),
      ),
    );
  }
}
