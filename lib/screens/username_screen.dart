import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import '../widgets/owner_check.dart';
import '../widgets/required_mark.dart';

/// 아이디 바꾸기: SNS로 가입할 때 자동으로 만들어진 아이디를 한 번 바꿉니다. 웹처럼 본인 확인이
/// 필요합니다(비밀번호가 있으면 비밀번호로, 없으면 [OwnerCheck]). 바꾸면 true로 닫힙니다.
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

  /// 테스트에서 바꿉니다([OwnerCheck]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<UsernameScreen> createState() => _UsernameScreenState();
}

class _UsernameScreenState extends State<UsernameScreen> {
  final _username = TextEditingController();
  final _password = TextEditingController();

  /// 본인 확인을 마치고 받은 티켓(10분, 한 번). 아이디가 거절되면 그대로 다시 씁니다.
  String? _ticket;
  String? _error;
  bool _busy = false;

  ApiClient get _api => widget.session.api;

  bool get _confirmed => widget.hasPassword || _ticket != null;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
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
          if (e.statusCode == 400 && !e.fields.containsKey('username')) {
            _ticket = null;
          }
          rethrow;
        }
      });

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
            keyboardType: TextInputType.visiblePassword, // 영문 자판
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
            if (_ticket == null)
              OwnerCheck(
                session: widget.session,
                onTicket: (ticket) => setState(() {
                  _ticket = ticket;
                  _error = null;
                }),
                links: widget.links,
                openBrowser: widget.openBrowser,
              )
            else
              const OwnerChecked(),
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
