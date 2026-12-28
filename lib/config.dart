import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import 'analytics/screen_analytics.dart';
import 'auth/session.dart';
import 'notification/push_config.dart';
import 'widgets/toast.dart';

/// 서버 주소는 빌드할 때 정합니다:
/// flutter build apk --dart-define=API_BASE_URL=https://example.com
///
/// 개발 빌드(debug·profile)에서만 기본값(안드로이드 에뮬레이터에서 본 PC의
/// localhost)과 http 주소를 쓸 수 있습니다. 출시 빌드는 https 주소를 꼭 넣어야 합니다.
const defaultApiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: kReleaseMode ? '' : 'http://10.0.2.2:8080',
);

/// 첫 화면 위쪽(앱 바)에 사이트 앱이 더하는 메뉴 하나.
class JavaboardMenu {
  const JavaboardMenu({
    required this.label,
    required this.icon,
    required this.builder,
  });

  /// 버튼 설명(길게 누르면 보임).
  final String label;
  final IconData icon;

  /// 누르면 열 화면.
  final Widget Function(BuildContext context, Session session) builder;
}

/// 사이트 앱(예: 2cpu-flutter)이 코어를 고치지 않고 바꿀 수 있는 것.
/// 아무것도 넣지 않으면 기본 javaboard 앱과 같습니다.
class JavaboardConfig {
  const JavaboardConfig({
    this.appName = 'javaboard',
    this.theme,
    this.apiBaseUrl = defaultApiBaseUrl,
    this.menus = const [],
    this.push = const PushConfig(),
    this.analytics,
  });

  /// 앱 이름(첫 화면 제목, 작업 전환 화면 이름).
  final String appName;

  /// 앱 테마. 없으면 기본(남색 계열).
  final ThemeData? theme;

  /// 서버 주소. 기본은 빌드할 때 넣은 API_BASE_URL.
  final String apiBaseUrl;

  /// 첫 화면 제목 줄에서 검색 앞에 더할 메뉴.
  final List<JavaboardMenu> menus;

  /// 푸시 알림(Firebase) 값. 기본은 빌드할 때 넣은 값이고, 없으면 푸시 없이 동작합니다.
  final PushConfig push;

  /// 바깥 통계(구글 애널리틱스 등). 없으면 아무것도 보내지 않습니다. 넣어도 관리자가 웹의 사이트 설정에서 켜야 보냅니다.
  final ScreenAnalytics? analytics;

  /// 앱이 쓰는 테마. 목록을 내려도 맨 위 줄의 색은 그대로이고, 화면 이름은 대표 색의 굵은 글자이고, 짧은 알림(SnackBar)은 웹의 알림과 같은 상자입니다
  /// (테마가 따로 정했으면 그 값을 씀).
  ThemeData get themeOrDefault {
    final theme = this.theme ??
        ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true);
    final top = theme.appBarTheme;
    final note = theme.snackBarTheme;
    return theme.copyWith(
        appBarTheme: top.copyWith(
            backgroundColor: top.backgroundColor ?? theme.colorScheme.surface,
            surfaceTintColor: top.surfaceTintColor ?? Colors.transparent,
            scrolledUnderElevation: top.scrolledUnderElevation ?? 0,
            titleTextStyle: top.titleTextStyle ??
                (theme.textTheme.titleMedium ?? const TextStyle()).copyWith(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: theme.colorScheme.primary)),
        snackBarTheme: note.copyWith(
            behavior: note.behavior ?? SnackBarBehavior.floating,
            backgroundColor: note.backgroundColor ?? noticeColor,
            contentTextStyle: note.contentTextStyle ??
                (theme.textTheme.bodyMedium ?? const TextStyle())
                    .copyWith(color: Colors.white, fontSize: 14, height: 1.5),
            actionTextColor: note.actionTextColor ?? Colors.white,
            shape: note.shape ??
                RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8))));
  }
}
