/// 사이트 앱(예: 2cpu-flutter)이 가져다 쓰는 javaboard 앱 코어.
///
/// ```dart
/// import 'package:javaboard_app/javaboard_app.dart';
/// Future<void> main() => runJavaboard(const JavaboardConfig(appName: '내 사이트'));
/// ```
library;

export 'analytics/screen_analytics.dart' show CountedScreen, ScreenAnalytics;
export 'api/api_client.dart';
export 'api/app_version.dart';
export 'app.dart';
export 'auth/session.dart';
export 'auth/signup_models.dart';
export 'board/article_models.dart';
export 'board/board_models.dart';
export 'config.dart';
export 'member/member_models.dart';
export 'member/member_name.dart';
export 'minigame/game_models.dart';
export 'notification/app_notification.dart';
export 'notification/firebase_start.dart';
export 'notification/push_config.dart';
export 'widgets/linked_text.dart' show TextPart;
