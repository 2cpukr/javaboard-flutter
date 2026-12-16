import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'api/token_store.dart';
import 'auth/session.dart';
import 'screens/board_list_screen.dart';

/// 서버 주소는 실행할 때 바꿀 수 있습니다:
/// flutter run --dart-define=API_BASE_URL=https://example.com
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8080', // 안드로이드 에뮬레이터에서 본 PC의 localhost
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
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
