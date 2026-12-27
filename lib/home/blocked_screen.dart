import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../auth/session.dart';

/// 앱을 쓸 수 없을 때의 화면: 점검 중(안내문)이거나 꼭 업데이트해야 할 때(스토어로).
class BlockedScreen extends StatelessWidget {
  const BlockedScreen(
      {super.key,
      required this.block,
      required this.appName,
      required this.onRetry});

  final AppBlock block;
  final String appName;

  /// "다시 확인"을 누르면 앱 설정을 다시 불러옵니다.
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final store = storeUrl(block.androidStoreUrl, block.iosStoreUrl);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                    block.maintenance
                        ? Icons.construction
                        : Icons.system_update,
                    size: 56,
                    color: theme.colorScheme.primary),
                const SizedBox(height: 16),
                Text(block.maintenance ? '점검 중입니다' : '업데이트가 필요합니다',
                    style: theme.textTheme.titleLarge),
                const SizedBox(height: 12),
                Text(
                  block.maintenance
                      ? (block.message.isEmpty
                          ? '잠시 뒤에 다시 이용해 주세요.'
                          : block.message)
                      : '지금 버전으로는 $appName 앱을 쓸 수 없습니다. 새 버전으로 업데이트해 주세요.',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 24),
                if (!block.maintenance && store != null)
                  FilledButton(
                    onPressed: () =>
                        launchUrl(store, mode: LaunchMode.externalApplication),
                    child: const Text('업데이트하기'),
                  ),
                TextButton(onPressed: onRetry, child: const Text('다시 확인')),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// 이 기기에 맞는 스토어 주소(https만). 없으면 null.
Uri? storeUrl(String? android, String? ios) {
  final url = defaultTargetPlatform == TargetPlatform.iOS ? ios : android;
  final uri = url == null ? null : Uri.tryParse(url);
  return uri != null && uri.scheme == 'https' ? uri : null;
}
