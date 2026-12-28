import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'push_config.dart';

/// 이 플랫폼의 Firebase 값. 넣지 않고 만든 앱이면 null.
FirebaseOptions? firebaseOptions(PushConfig config) {
  if (kIsWeb) return null;
  if (defaultTargetPlatform == TargetPlatform.android && config.android) {
    return FirebaseOptions(
        apiKey: config.androidApiKey,
        appId: config.androidAppId,
        messagingSenderId: config.senderId,
        projectId: config.projectId);
  }
  if (defaultTargetPlatform == TargetPlatform.iOS && config.ios) {
    return FirebaseOptions(
        apiKey: config.iosApiKey,
        appId: config.iosAppId,
        messagingSenderId: config.senderId,
        projectId: config.projectId,
        iosBundleId: config.iosBundleId.isEmpty ? null : config.iosBundleId);
  }
  return null;
}

Future<void>? _started;

/// Firebase를 켭니다. 푸시와 통계가 함께 불러도 한 번만 켭니다.
Future<void> startFirebase(FirebaseOptions options) =>
    _started ??= Firebase.initializeApp(options: options);
