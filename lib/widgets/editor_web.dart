import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// 서버의 편집기 화면(`/app/editor`)과 이야기하는 통로. 화면이 보내는 말은 [onMessage]로 받고,
/// 화면의 함수(`javaboardApp.…`)는 [call]로 부릅니다. 시험에서는 가짜를 씁니다.
abstract class EditorWeb {
  Widget get view;

  Future<void> call(String function, [List<Object?> arguments = const []]);

  /// 처음부터 다시 엽니다.
  void reload();
}

/// 편집기 화면이 보내는 말과, 화면이 묻는 것(링크·동영상 주소), 화면을 열지 못했을 때.
class EditorWebEvents {
  const EditorWebEvents(
      {required this.onMessage,
      required this.onFailed,
      required this.onTell,
      required this.onAsk});

  final void Function(Map<String, dynamic> message) onMessage;
  final VoidCallback onFailed;
  final Future<void> Function(String text) onTell;
  final Future<String?> Function(String question, String start) onAsk;
}

typedef EditorWebMaker = EditorWeb Function(Uri page, EditorWebEvents events);

/// 웹뷰로 여는 편집기 화면. 이 화면 밖으로는 나가지 않고, 로그인 토큰은 넘기지 않습니다.
class WebViewEditor implements EditorWeb {
  WebViewEditor(this._page, EditorWebEvents events) {
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel('JavaboardApp', onMessageReceived: (message) {
        try {
          final json = jsonDecode(message.message);
          if (json is Map<String, dynamic>) events.onMessage(json);
        } on FormatException {
          // 편집기 화면이 보낸 말이 아닙니다.
        }
      })
      ..setNavigationDelegate(NavigationDelegate(
        onNavigationRequest: (request) =>
            !request.isMainFrame || request.url == '$_page'
                ? NavigationDecision.navigate
                : NavigationDecision.prevent,
        onWebResourceError: (error) {
          if (!(error.isForMainFrame ?? false)) return;
          // 개발 때 까닭을 볼 수 있게(예: http 주소를 막은 안드로이드).
          if (kDebugMode) debugPrint('편집기 화면: ${error.description}');
          events.onFailed();
        },
      ))
      ..setOnJavaScriptAlertDialog((request) => events.onTell(request.message))
      // 취소하면 null을 돌려줄 수 없어, 처음 글자를 그대로 둡니다(바뀐 것이 없음).
      ..setOnJavaScriptTextInputDialog((request) async =>
          await events.onAsk(request.message, request.defaultText ?? '') ??
          request.defaultText ??
          '')
      ..loadRequest(_page);
  }

  final Uri _page;
  final _controller = WebViewController();

  @override
  Widget get view => WebViewWidget(controller: _controller);

  @override
  Future<void> call(String function, [List<Object?> arguments = const []]) =>
      _controller.runJavaScript(
          'javaboardApp.$function(${arguments.map(jsonEncode).join(',')})');

  @override
  void reload() => _controller.loadRequest(_page);
}
