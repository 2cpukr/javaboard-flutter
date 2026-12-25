import 'package:flutter/material.dart';

import '../api/api_client.dart';
import '../auth/session.dart';
import 'paged_list.dart';

/// 내 정보 맨 위: 이메일 인증이 남았으면([Session.emailAwaited]) 무엇을 해야 하고 언제까지인지 알리는
/// 카드. 인증을 마치면 없어집니다.
class EmailAwaitedCard extends StatelessWidget {
  const EmailAwaitedCard({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final awaited = session.emailAwaited;
          if (awaited == null) return const SizedBox.shrink();
          final theme = Theme.of(context);
          return Card(
            margin: const EdgeInsets.only(bottom: 20),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('이메일 인증이 남았습니다', style: theme.textTheme.titleSmall),
                  const SizedBox(height: 6),
                  Text('${awaited.email} 주소로 보낸 메일의 링크를 누르면 '
                      '글·댓글·쪽지를 쓸 수 있습니다.'),
                  if (awaited.cancelDate case final date?) ...[
                    const SizedBox(height: 4),
                    Text('$date까지 인증하지 않으면 가입이 취소됩니다.',
                        style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant)),
                  ],
                  Align(
                      alignment: Alignment.centerRight,
                      child: _ResendButton(session)),
                ],
              ),
            ),
          );
        },
      );
}

/// 댓글 칸이 없는 이유가 이메일 인증일 때 댓글 아래에 두는 안내.
class EmailAwaitedLine extends StatelessWidget {
  const EmailAwaitedLine({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Column(children: [
        Text('이메일 인증을 마치면 댓글을 쓸 수 있습니다.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
        _ResendButton(session),
      ]),
    );
  }
}

class _ResendButton extends StatefulWidget {
  const _ResendButton(this.session);

  final Session session;

  @override
  State<_ResendButton> createState() => _ResendButtonState();
}

class _ResendButtonState extends State<_ResendButton> {
  bool _busy = false;

  Future<void> _resend() async {
    setState(() => _busy = true);
    try {
      await widget.session.resendVerification();
      if (mounted) toast(context, '인증 메일을 다시 보냈습니다.');
    } catch (e) {
      if (mounted) toast(context, '$e');
      // 다른 곳에서 이미 인증했습니다.
      if (e is ApiException && e.statusCode == 400) {
        widget.session.renewEmailAwaited();
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => TextButton(
      onPressed: _busy ? null : _resend, child: const Text('인증 메일 다시 보내기'));
}
