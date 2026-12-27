/// 푸시 알림(Firebase)에 붙을 앱의 번호들. Firebase 콘솔에서 받은 설정 파일(`google-services.json`,
/// `GoogleService-Info.plist`)에 있는 값이며, 빌드할 때 넣습니다(README "푸시 알림 켜기"):
/// flutter build apk --dart-define-from-file=firebase.json
///
/// 넣지 않으면 푸시 없는 앱이 됩니다.
class PushConfig {
  const PushConfig({
    this.projectId = const String.fromEnvironment('FIREBASE_PROJECT_ID'),
    this.senderId = const String.fromEnvironment('FIREBASE_SENDER_ID'),
    this.androidAppId = const String.fromEnvironment('FIREBASE_ANDROID_APP_ID'),
    this.androidApiKey =
        const String.fromEnvironment('FIREBASE_ANDROID_API_KEY'),
    this.iosAppId = const String.fromEnvironment('FIREBASE_IOS_APP_ID'),
    this.iosApiKey = const String.fromEnvironment('FIREBASE_IOS_API_KEY'),
    this.iosBundleId = const String.fromEnvironment('FIREBASE_IOS_BUNDLE_ID'),
  });

  final String projectId;
  final String senderId;
  final String androidAppId;
  final String androidApiKey;
  final String iosAppId;
  final String iosApiKey;
  final String iosBundleId;

  bool get android => _all([projectId, senderId, androidAppId, androidApiKey]);

  bool get ios => _all([projectId, senderId, iosAppId, iosApiKey]);

  static bool _all(List<String> values) => values.every((v) => v.isNotEmpty);
}
