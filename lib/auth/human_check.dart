import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 사이트가 회원가입에 사람 확인(Cloudflare Turnstile)을 켰을 때, 가입을 보낸 뒤 아래에서 올라오는 창.
/// 서버의 확인 화면(`/challenge/app`)이 준 티켓을 돌려줍니다. 닫으면 null.
Future<String?> askHuman(BuildContext context, Uri page, HumanCheckWeb web) =>
    showModalBottomSheet<String>(
      context: context,
      // 글자를 키운 폰에서도 잘리지 않게.
      isScrollControlled: true,
      builder: (context) => _HumanCheckSheet(page: page, web: web),
    );

/// 확인 화면을 그리는 것. 통과하면 [onTicket], 화면을 열지 못했으면 [onFailed]. 시험에서는 가짜를 씁니다.
typedef HumanCheckWeb = Widget Function(
  Uri page,
  ValueChanged<String> onTicket,
  VoidCallback onFailed,
);

class _HumanCheckSheet extends StatefulWidget {
  const _HumanCheckSheet({required this.page, required this.web});

  final Uri page;
  final HumanCheckWeb web;

  @override
  State<_HumanCheckSheet> createState() => _HumanCheckSheetState();
}

class _HumanCheckSheetState extends State<_HumanCheckSheet> {
  bool _failed = false;
  bool _done = false;

  late final Widget _web = widget.web(
    widget.page,
    (ticket) {
      // 화면이 두 번 말해도 창은 한 번만 닫습니다(그 뒤의 가입 화면까지 닫지 않게).
      if (_done || !mounted) return;
      _done = true;
      Navigator.of(context).pop(ticket);
    },
    () {
      if (mounted) setState(() => _failed = true);
    },
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 12, 12, 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    '사람인지 확인해 주세요',
                    style: theme.textTheme.titleMedium,
                  ),
                ),
                IconButton(
                  onPressed: () => Navigator.of(context).pop(),
                  tooltip: '닫기',
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
            Text(
              '확인되면 바로 가입됩니다.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: SizedBox(
                // 위젯(300x65)과, 확인하지 못했을 때 그 위의 한 줄.
                height: 150,
                width: double.infinity,
                child: _failed
                    ? const Center(
                        child: Text(
                          '확인 화면을 열지 못했습니다.\n인터넷 연결을 확인하고 다시 시도해 주세요.',
                          textAlign: TextAlign.center,
                        ),
                      )
                    : _web,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 웹뷰로 여는 확인 화면. 이 화면 밖으로는 나가지 않고, 가입 칸에 쓴 것은 넘기지 않습니다.
class WebViewHumanCheck extends StatefulWidget {
  const WebViewHumanCheck(this.page, this.onTicket, this.onFailed, {super.key});

  final Uri page;
  final ValueChanged<String> onTicket;
  final VoidCallback onFailed;

  @override
  State<WebViewHumanCheck> createState() => _WebViewHumanCheckState();
}

class _WebViewHumanCheckState extends State<WebViewHumanCheck> {
  late final _controller = WebViewController()
    ..setJavaScriptMode(JavaScriptMode.unrestricted)
    ..setBackgroundColor(Colors.transparent)
    ..addJavaScriptChannel(
      'JavaboardApp',
      onMessageReceived: (message) {
        if (readHumanTicket(message.message) case final ticket?) {
          widget.onTicket(ticket);
        }
      },
    )
    ..setNavigationDelegate(
      NavigationDelegate(
        onNavigationRequest: (request) =>
            !request.isMainFrame || request.url == '${widget.page}'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent,
        onWebResourceError: (error) {
          if (!(error.isForMainFrame ?? false)) return;
          if (kDebugMode) debugPrint('사람 확인 화면: ${error.description}');
          widget.onFailed();
        },
      ),
    )
    ..loadRequest(widget.page);

  @override
  Widget build(BuildContext context) => WebViewWidget(controller: _controller);
}

/// 확인 화면이 보낸 말(`{"type": "human", "ticket": …}`)에서 티켓. 다른 말이면 null.
String? readHumanTicket(String message) {
  try {
    final json = jsonDecode(message);
    if (json case {'type': 'human', 'ticket': final String ticket}
        when ticket.isNotEmpty) {
      return ticket;
    }
  } on FormatException {
    // 확인 화면이 보낸 말이 아닙니다.
  }
  return null;
}
