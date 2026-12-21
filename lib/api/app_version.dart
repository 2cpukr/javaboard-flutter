import 'package:flutter/foundation.dart';
import 'package:package_info_plus/package_info_plus.dart';

/// 서버에 알릴 이 앱의 버전과 플랫폼. 서버는 이것으로 플랫폼마다 정한 최소 버전보다
/// 낮은 앱을 막습니다.
///
/// 버전은 설치된 앱에서 읽으므로 사이트 앱은 자기 pubspec.yaml의 version을 보내게 됩니다.
/// 읽지 못하면 버전을 빼고, 안드로이드·iOS가 아니면 플랫폼을 뺍니다(서버가 버전을 보지 않음).
Future<Map<String, String>> appVersionHeaders() async {
  String? version;
  try {
    version = (await PackageInfo.fromPlatform()).version;
  } catch (_) {}
  final platform = kIsWeb
      ? null
      : switch (defaultTargetPlatform) {
          TargetPlatform.android => 'android',
          TargetPlatform.iOS => 'ios',
          _ => null,
        };
  return {
    if (version != null && version.isNotEmpty) 'X-App-Version': version,
    if (platform != null) 'X-App-Platform': platform,
  };
}
