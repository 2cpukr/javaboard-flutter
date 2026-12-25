import 'package:flutter/material.dart';

import '../auth/session.dart';
import '../widgets/owner_check.dart';

/// 비밀번호가 없는 계정이 중요한 일(이메일·비밀번호 바꾸기, SNS 연동, 탈퇴)을 하기 전의 본인 확인 화면.
/// 확인하고 [action] 버튼을 누르면 받은 티켓으로 닫힙니다(취소하면 null).
class OwnerCheckScreen extends StatefulWidget {
  const OwnerCheckScreen({
    super.key,
    required this.session,
    required this.title,
    required this.text,
    required this.action,
    this.links,
    this.openBrowser,
  });

  final Session session;
  final String title;

  /// 무엇을 하려는지와 하고 나면 어떻게 되는지.
  final String text;
  final String action;

  /// 테스트에서 바꿉니다([OwnerCheck]).
  final Stream<Uri>? links;
  final Future<bool> Function(Uri)? openBrowser;

  @override
  State<OwnerCheckScreen> createState() => _OwnerCheckScreenState();
}

class _OwnerCheckScreenState extends State<OwnerCheckScreen> {
  String? _ticket;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.title)),
      body: ListView(padding: const EdgeInsets.all(16), children: [
        Text(widget.text),
        const SizedBox(height: 24),
        if (_ticket == null)
          OwnerCheck(
            session: widget.session,
            onTicket: (ticket) => setState(() => _ticket = ticket),
            links: widget.links,
            openBrowser: widget.openBrowser,
          )
        else
          const OwnerChecked(),
        const SizedBox(height: 24),
        FilledButton(
          onPressed:
              _ticket == null ? null : () => Navigator.of(context).pop(_ticket),
          child: Text(widget.action),
        ),
      ]),
    );
  }
}
