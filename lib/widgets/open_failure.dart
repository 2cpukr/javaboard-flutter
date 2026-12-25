import 'package:flutter/material.dart';

import '../api/api_client.dart';

/// 화면이나 목록을 받지 못한 이유와, 그 자리에서 할 수 있는 일(다시 시도, 비회원이 막혔으면 로그인).
class OpenFailure extends StatelessWidget {
  const OpenFailure(this.error, {super.key, this.onRetry, this.onLogIn});

  final Object error;

  /// 다시 받습니다. 다시 해도 같을 것(없는 글, 볼 수 없는 글)에는 버튼을 두지 않습니다.
  final VoidCallback? onRetry;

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
        if (onRetry != null && (error is! ApiException || error.temporary)) ...[
          const SizedBox(height: 12),
          OutlinedButton(onPressed: onRetry, child: const Text('다시 시도')),
        ],
      ]),
    );
  }
}

/// 내용이 아직 없는 화면: 받는 중이거나, [error]가 있으면 받지 못한 것.
class LoadingBody extends StatelessWidget {
  const LoadingBody({super.key, required this.error, required this.onRetry});

  /// [FutureBuilder]의 것. 다시 받는 동안에는 앞의 오류를 보이지 않습니다. [onRetry]에서 새로 받는 Future에는
  /// `ignore()`를 붙입니다(화면을 다시 그리기 전에 실패해도 처리하지 않은 오류가 되지 않게).
  LoadingBody.of(AsyncSnapshot<Object?> snap, {Key? key, required this.onRetry})
      : error =
            snap.connectionState == ConnectionState.done ? snap.error : null,
        super(key: key);

  final Object? error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
      child: error == null
          ? const CircularProgressIndicator()
          : OpenFailure(error!, onRetry: onRetry));
}
