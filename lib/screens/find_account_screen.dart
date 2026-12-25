import 'package:flutter/material.dart';

import '../auth/session.dart';

/// 아이디 찾기·비밀번호 찾기. 가입한 이메일로 아이디나 비밀번호를 다시 정하는 주소를
/// 보냅니다. 회원인지 알려 주지 않으려고 서버는 늘 같은 답을 합니다.
class FindAccountScreen extends StatefulWidget {
  const FindAccountScreen(
      {super.key, required this.session, required this.password});

  final Session session;

  /// true면 비밀번호 찾기, false면 아이디 찾기.
  final bool password;

  @override
  State<FindAccountScreen> createState() => _FindAccountScreenState();
}

class _FindAccountScreenState extends State<FindAccountScreen> {
  final _username = TextEditingController();
  final _email = TextEditingController();
  bool _busy = false;
  bool _sent = false;
  String? _error;

  @override
  void dispose() {
    _username.dispose();
    _email.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.session.api.post(
        widget.password
            ? '/api/v1/auth/find-password'
            : '/api/v1/auth/find-username',
        {
          if (widget.password) 'username': _username.text.trim(),
          'email': _email.text.trim(),
        },
      );
      if (mounted) setState(() => _sent = true);
    } catch (e) {
      if (mounted) setState(() => _error = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final what = widget.password ? '비밀번호 찾기' : '아이디 찾기';
    return Scaffold(
      appBar: AppBar(title: Text(what)),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: _sent
            ? [
                Icon(Icons.mark_email_read_outlined,
                    size: 48, color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(
                  widget.password
                      ? '입력한 정보와 맞는 회원이 있으면 비밀번호를 다시 정하는 주소를 메일로 보냈습니다.'
                      : '입력한 이메일로 가입한 회원이 있으면 아이디를 메일로 보냈습니다.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text('메일이 안 보이면 스팸함도 확인해 주세요.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodySmall),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('로그인으로 돌아가기'),
                ),
              ]
            : [
                Text(widget.password
                    ? '아이디와 가입한 이메일을 입력하면 비밀번호를 다시 정하는 주소를 메일로 보내 드립니다.'
                    : '가입한 이메일을 입력하면 아이디를 메일로 보내 드립니다.'),
                const SizedBox(height: 16),
                if (widget.password) ...[
                  TextField(
                    controller: _username,
                    decoration: const InputDecoration(labelText: '아이디'),
                    keyboardType: TextInputType.visiblePassword, // 영문 자판
                    autocorrect: false,
                    autofillHints: const [AutofillHints.username],
                    textInputAction: TextInputAction.next,
                  ),
                  const SizedBox(height: 12),
                ],
                TextField(
                  controller: _email,
                  decoration: const InputDecoration(labelText: '이메일'),
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  onSubmitted: (_) => _submit(),
                ),
                if (_error != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(_error!,
                        style: TextStyle(color: theme.colorScheme.error)),
                  ),
                const SizedBox(height: 24),
                FilledButton(
                  onPressed: _busy ? null : _submit,
                  child: const Text('메일 보내기'),
                ),
              ],
      ),
    );
  }
}
