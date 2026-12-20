import 'package:flutter/material.dart';

import '../auth/session.dart';
import 'register_screen.dart';

/// 아이디 로그인. SNS 로그인은 다음 단계에서 위쪽에 버튼으로 붙입니다.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.session});

  final Session session;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _busy = false;
  bool _showPassword = false;
  String? _error;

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
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() => _error = '$e');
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
        ],
      ),
    );
  }
}
