import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'analytics/screen_analytics.dart';
import 'api/api_client.dart';
import 'api/app_version.dart';
import 'api/token_store.dart';
import 'auth/session.dart';
import 'config.dart';
import 'home/blocked_screen.dart';
import 'home/home_shell.dart';
import 'notification/push_alerts.dart';
import 'notification/push_device.dart';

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

/// 앱을 띄웁니다. 기본 앱과 사이트 앱의 main()이 모두 이것을 부릅니다.
Future<void> runJavaboard(
    [JavaboardConfig config = const JavaboardConfig()]) async {
  WidgetsFlutterBinding.ensureInitialized();
  final problem =
      serverAddressProblem(config.apiBaseUrl, release: kReleaseMode);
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
  final session = Session(ApiClient(
      baseUrl: config.apiBaseUrl,
      tokens: SecureTokenStore(),
      appHeaders: await appVersionHeaders()));
  // 서버의 답을 기다리지 않고 첫 화면의 틀부터 그립니다. 내용은 답이 오는 대로 채웁니다.
  session.start();
  if (FirebasePush.of(config.push) case final device?) {
    session.push = PushAlerts(session, device)..start();
  }
  if (config.analytics case final analytics?) {
    session.screens = ScreenCounts(session, analytics)..start();
  }
  runApp(JavaboardApp(session: session, config: config));
}

class JavaboardApp extends StatelessWidget {
  const JavaboardApp({
    super.key,
    required this.session,
    this.config = const JavaboardConfig(),
  });

  final Session session;
  final JavaboardConfig config;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: config.appName,
      theme: config.themeOrDefault,
      // 오려두기·복사·뒤로 같은 Flutter의 기본 글자도 한국어로.
      locale: const Locale('ko'),
      supportedLocales: const [Locale('ko')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      // 점검 중이거나 꼭 업데이트해야 하면 그 안내만 보여 줍니다.
      home: ListenableBuilder(
        listenable: session,
        builder: (context, _) {
          final block = session.block;
          return block == null
              ? HomeShell(session: session, config: config)
              : BlockedScreen(
                  block: block,
                  appName: config.appName,
                  onRetry: session.loadAppInfo);
        },
      ),
    );
  }
}
