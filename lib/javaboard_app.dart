/// 사이트 앱(예: 2cpu-flutter)이 가져다 쓰는 javaboard 앱 코어.
///
/// ```dart
/// import 'package:javaboard_app/javaboard_app.dart';
/// Future<void> main() => runJavaboard(const JavaboardConfig(appName: '내 사이트'));
/// ```
library;

export 'api/api_client.dart';
export 'api/app_version.dart';
export 'api/models.dart';
export 'app.dart';
export 'auth/session.dart';
export 'config.dart';
export 'member/member_name.dart';
export 'notification/push_config.dart';
