import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// 글이나 글 목록을 열지 못한 이유. 로그인하지 않아서일 수 있으면 로그인 버튼도 보입니다.
class OpenFailure extends StatelessWidget {
  const OpenFailure(this.error, {super.key, required this.onLogIn});

  final Object error;

  /// 로그인 화면을 엽니다. 이미 로그인했으면 null.
  final VoidCallback? onLogIn;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final error = this.error;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Text('$error', textAlign: TextAlign.center),
        if (onLogIn != null && error is ApiException && error.refused) ...[
          const SizedBox(height: 4),
          Text('회원이라면 로그인한 뒤 볼 수 있어요.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant)),
          const SizedBox(height: 16),
          FilledButton(onPressed: onLogIn, child: const Text('로그인')),
        ],
      ]),
    );
  }
}
