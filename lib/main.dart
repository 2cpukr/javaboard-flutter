import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'api/token_store.dart';
import 'auth/session.dart';
import 'screens/board_list_screen.dart';

/// 서버 주소는 빌드할 때 정합니다:
/// flutter build apk --dart-define=API_BASE_URL=https://example.com
///
/// 개발 빌드(debug·profile)에서만 기본값(안드로이드 에뮬레이터에서 본 PC의
/// localhost)과 http 주소를 쓸 수 있습니다. 출시 빌드는 https 주소를 꼭 넣어야 합니다.
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: kReleaseMode ? '' : 'http://10.0.2.2:8080',
);

/// 서버 주소에 문제가 있으면 그 이유, 괜찮으면 null.
String? serverAddressProblem(String url, {required bool release}) {
  final uri = Uri.tryParse(url);
  if (url.isEmpty || uri == null || !uri.hasScheme || uri.host.isEmpty) {
    return '서버 주소가 없습니다. --dart-define=API_BASE_URL=https://... 로 빌드해 주세요.';
  }
  if (uri.scheme == 'https') return null;
  if (uri.scheme == 'http' && !release) return null;
  return '출시 빌드는 https 서버 주소만 쓸 수 있습니다. (지금: $url)';
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final problem = serverAddressProblem(apiBaseUrl, release: kReleaseMode);
  if (problem != null) {
    runApp(MaterialApp(
      home: Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Text(problem, textAlign: TextAlign.center),
          ),
        ),
      ),
    ));
    return;
  }
  final session =
      Session(ApiClient(baseUrl: apiBaseUrl, tokens: SecureTokenStore()));
  await Future.wait([session.loadAppInfo(), session.restore()]);
  runApp(JavaboardApp(session: session));
}

class JavaboardApp extends StatelessWidget {
  const JavaboardApp({super.key, required this.session});

  final Session session;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'javaboard',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: BoardListScreen(session: session),
    );
  }
}
