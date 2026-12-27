import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';

import 'push_config.dart';

/// 폰에 온 푸시 하나: 제목, 내용, 서버가 넣은 값(`notificationId` 등).
class PushMessage {
  const PushMessage({this.title = '', this.body = '', this.data = const {}});

  final String title;
  final String body;
  final Map<String, dynamic> data;

  /// 알림 목록의 번호.
  int? get notificationId => int.tryParse('${data['notificationId']}');
}

/// 이 폰의 푸시 기능([FirebasePush], 시험에서는 가짜).
abstract class PushDevice {
  Future<void> start();

  /// 알림을 보여도 되는지 폰에 묻습니다(처음 한 번만 물음창이 뜨고, 그 뒤에는 고른 대로).
  Future<bool> askPermission();

  /// 이 폰의 주소(토큰). 아직 받을 수 없으면 null.
  Future<String?> token();

  /// 토큰이 바뀔 때.
  Stream<String> get newTokens;

  /// 토큰을 버립니다(로그아웃).
  Future<void> dropToken();

  /// 앱을 보고 있을 때 온 푸시(폰이 따로 보여 주지 않음).
  Stream<PushMessage> get arrived;

  /// 폰의 알림을 눌러 앱으로 돌아올 때.
  Stream<PushMessage> get opened;

  /// 꺼져 있던 앱을 켠 푸시.
  Future<PushMessage?> launchedBy();
}

/// Firebase Cloud Messaging.
class FirebasePush implements PushDevice {
  FirebasePush._(this._options);

  /// 이 플랫폼의 값이 없으면 null(푸시 없음).
  static FirebasePush? of(PushConfig config) {
    if (kIsWeb) return null;
    if (defaultTargetPlatform == TargetPlatform.android && config.android) {
      return FirebasePush._(FirebaseOptions(
          apiKey: config.androidApiKey,
          appId: config.androidAppId,
          messagingSenderId: config.senderId,
          projectId: config.projectId));
    }
    if (defaultTargetPlatform == TargetPlatform.iOS && config.ios) {
      return FirebasePush._(FirebaseOptions(
          apiKey: config.iosApiKey,
          appId: config.iosAppId,
          messagingSenderId: config.senderId,
          projectId: config.projectId,
          iosBundleId: config.iosBundleId.isEmpty ? null : config.iosBundleId));
    }
    return null;
  }

  final FirebaseOptions _options;

  FirebaseMessaging get _messaging => FirebaseMessaging.instance;

  @override
  Future<void> start() => Firebase.initializeApp(options: _options);

  @override
  Future<bool> askPermission() async {
    final settings = await _messaging.requestPermission();
    return settings.authorizationStatus == AuthorizationStatus.authorized ||
        settings.authorizationStatus == AuthorizationStatus.provisional;
  }

  @override
  Future<String?> token() => _messaging.getToken();

  @override
  Stream<String> get newTokens => _messaging.onTokenRefresh;

  @override
  Future<void> dropToken() => _messaging.deleteToken();

  @override
  Stream<PushMessage> get arrived => FirebaseMessaging.onMessage.map(_read);

  @override
  Stream<PushMessage> get opened =>
      FirebaseMessaging.onMessageOpenedApp.map(_read);

  @override
  Future<PushMessage?> launchedBy() async {
    final message = await _messaging.getInitialMessage();
    return message == null ? null : _read(message);
  }

  static PushMessage _read(RemoteMessage message) => PushMessage(
      title: message.notification?.title ?? '',
      body: message.notification?.body ?? '',
      data: message.data);
}
