import 'package:flutter/material.dart';

import '../api/models.dart';
import '../auth/session.dart';
import '../widgets/password_field.dart';
import 'register_screen.dart';

/// SNS 계정의 이메일로 이미 가입한 계정이 있을 때: 그 계정의 비밀번호가 맞으면 연동하고 로그인합니다
/// (웹 /login/social/link와 같음). 다른 이메일로 새로 가입할 수도 있습니다. 로그인되면 true로 닫힙니다.
class SocialLinkScreen extends StatefulWidget {
  const SocialLinkScreen({
    super.key,
    required this.session,
    required this.social,
  });

  final Session session;

  /// 같은 이메일의 계정([SocialSignup.account])이 있는 SNS 계정.
  final SocialSignup social;

  @override
  State<SocialLinkScreen> createState() => _SocialLinkScreenState();
}

class _SocialLinkScreenState extends State<SocialLinkScreen> {
  final _password = TextEditingController();
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  Future<void> _link() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.socialLink(widget.social, _password.text);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _register() async {
    final joined = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            RegisterScreen(session: widget.session, social: widget.social),
      ),
    );
    if (joined == true && mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final account = widget.social.account!;
    final username = account.username;
    return Scaffold(
      appBar: AppBar(title: const Text('계정 연동')),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: widget.social.provider,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const TextSpan(text: ' 계정의 이메일로 이미 가입한 계정'),
                if (username != null) TextSpan(text: '($username)'),
                const TextSpan(text: '이 있습니다.'),
              ],
            ),
            style: text.bodyLarge,
          ),
          const SizedBox(height: 4),
          Text(
            account.refusal ?? '비밀번호를 입력하면 연동하고 로그인합니다.',
            style: text.bodyMedium,
          ),
          if (account.refusal == null) ...[
            const SizedBox(height: 8),
            PasswordField(
              controller: _password,
              decoration: InputDecoration(
                labelText: '비밀번호',
                errorText: _error,
                errorMaxLines: 3,
              ),
              eye: widget.session.passwordReveal,
              onSubmitted: (_) => _link(),
            ),
            const SizedBox(height: 24),
            FilledButton(
              onPressed: _busy ? null : _link,
              child: const Text('연동하고 로그인'),
            ),
          ],
          const SizedBox(height: 8),
          TextButton(
            onPressed: _busy ? null : _register,
            child: const Text('다른 이메일로 새로 가입'),
          ),
        ],
      ),
    );
  }
}
