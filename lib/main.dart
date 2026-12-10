import 'package:flutter/material.dart';

import 'api/api_client.dart';
import 'screens/board_list_screen.dart';

/// 서버 주소는 실행할 때 바꿀 수 있습니다:
/// flutter run --dart-define=API_BASE_URL=https://example.com
const apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://10.0.2.2:8080', // 안드로이드 에뮬레이터에서 본 PC의 localhost
);

void main() {
  runApp(JavaboardApp(api: ApiClient(baseUrl: apiBaseUrl)));
}

class JavaboardApp extends StatelessWidget {
  const JavaboardApp({super.key, required this.api});

  final ApiClient api;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'javaboard',
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: BoardListScreen(api: api),
    );
  }
}
