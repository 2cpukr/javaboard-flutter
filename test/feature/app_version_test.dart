import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../bin/bump_version.dart';
import '../support/fake_server.dart';

void _installed(String version) => PackageInfo.setMockInitialValues(
    appName: '내 사이트',
    packageName: 'com.example',
    version: version,
    buildNumber: '7',
    buildSignature: '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('설치된 앱의 버전과 플랫폼을 알린다', () async {
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
    _installed('1.4.2');
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    expect(await appVersionHeaders(),
        {'X-App-Version': '1.4.2', 'X-App-Platform': 'android'});
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    expect(await appVersionHeaders(),
        {'X-App-Version': '1.4.2', 'X-App-Platform': 'ios'});
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
    expect(await appVersionHeaders(), {'X-App-Version': '1.4.2'});
  });

  test('모든 요청에 붙는다: 보통 요청, 파일 올리기, 사진 받기, 토큰 갱신', () async {
    final seen = <String, String?>{};
    final api = ApiClient(
        baseUrl: 'http://server',
        appHeaders: const {'X-App-Version': '1.4.2', 'X-App-Platform': 'ios'},
        client: MockClient((req) async {
          seen[req.url.path] = '${req.headers['X-App-Platform']} '
              '${req.headers['X-App-Version']}';
          return switch (req.url.path) {
            '/expired' => json({'detail': '만료'}, 401),
            '/api/v1/auth/refresh' => json({'detail': '거절'}, 401),
            _ => http.Response('{}', 200),
          };
        }));
    await api.tokens.save({'accessToken': 'a', 'refreshToken': 'r'});
    await api.get('/get');
    await api.upload('/upload', 'file', [1], 'a.png');
    await api.getBytes('/image');
    await expectLater(api.get('/expired'), throwsA(isA<ApiException>()));
    expect(seen, {
      for (final path in [
        '/get',
        '/upload',
        '/image',
        '/expired',
        '/api/v1/auth/refresh'
      ])
        path: 'ios 1.4.2'
    });
  });

  test('새 버전 내기: 버전과 빌드 번호만 올린다', () {
    const pubspec = 'name: a\nversion: 0.1.9+12\n\nenvironment:\n';
    expect(
        bumpVersion(pubspec), 'name: a\nversion: 0.1.10+13\n\nenvironment:\n');
    expect(bumpVersion(pubspec, '1.0.0'), contains('version: 1.0.0+13\n'));
    for (final wrong in ['0.1.9', '0.0.10', '1.0', 'v1.0.0']) {
      expect(() => bumpVersion(pubspec, wrong), throwsFormatException,
          reason: wrong);
    }
    expect(() => bumpVersion('name: a\n'), throwsFormatException);
  });
}
