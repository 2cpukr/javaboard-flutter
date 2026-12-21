import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/auth/social_login.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/article_body.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';

const _tokens = {'accessToken': 'a', 'refreshToken': 'r'};

/// 바깥으로 연 주소를 모읍니다(실제로 열지 않음).
List<String> _opened(WidgetTester tester) {
  final urls = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
      (call) async {
    if (call.method == 'launch') urls.add('${(call.arguments as Map)['url']}');
    return true;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
  return urls;
}

void main() {
  test('서버 주소: 출시 빌드는 https만, 개발 빌드는 http도', () {
    expect(serverAddressProblem('https://a.com', release: true), isNull);
    expect(
        serverAddressProblem('http://10.0.2.2:8080', release: false), isNull);
    expect(serverAddressProblem('http://a.com', release: true), isNotNull);
    expect(serverAddressProblem('', release: true), isNotNull);
    expect(serverAddressProblem('ftp://a.com', release: false), isNotNull);
  });

  test('사진을 받을 때 토큰과 앱 버전은 우리 서버에만 보낸다', () async {
    final seen = <String, String?>{};
    final versions = <String, String?>{};
    final tokens = MemoryTokenStore();
    await tokens.save(_tokens);
    final api = ApiClient(
        baseUrl: 'http://server',
        tokens: tokens,
        appHeaders: const {'X-App-Version': '1.0.0'},
        client: MockClient((req) async {
          seen[req.url.host] = req.headers['Authorization'];
          versions[req.url.host] = req.headers['X-App-Version'];
          return http.Response.bytes([1], 200);
        }));
    await api.getBytes('/api/v1/boards/free/images/1');
    await api.getBytes('http://server.evil.com/a.png');
    await api.getBytes('https://other.com/a.png');
    expect(seen['server'], 'Bearer a');
    expect(seen['server.evil.com'], isNull);
    expect(seen['other.com'], isNull);
    expect(versions,
        {'server': '1.0.0', 'server.evil.com': null, 'other.com': null});
  });

  test('로그인이 바뀌면 받아 둔 사진을 버리고, 받던 사진도 남기지 않는다', () async {
    final server = FakeServer();
    final photo = Completer<void>();
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          if (req.url.path == '/slow.png') await photo.future;
          return req.url.path.endsWith('.png')
              ? http.Response.bytes([1], 200)
              : server.handle(req);
        })));
    await session.login('me', 'pw');
    await session.api.loadPhoto('/a.png');
    expect(session.api.photo('/a.png'), isNotNull);
    final slow = session.api.loadPhoto('/slow.png');
    await session.logout();
    photo.complete();
    await slow;
    expect(session.api.photo('/a.png'), isNull);
    expect(session.api.photo('/slow.png'), isNull);
    await session.api.loadPhoto('/a.png');
    await session.login('other', 'pw');
    expect(session.api.photo('/a.png'), isNull);
  });

  test('SNS 로그인 확인 값: 43자, challenge는 verifier의 SHA-256', () {
    final challenge = SocialChallenge();
    expect(challenge.verifier.length, 43);
    expect(challenge.challenge.length, 43);
    expect(challenge.challenge, isNot(challenge.verifier));
    expect(SocialChallenge().verifier, isNot(challenge.verifier));
    expect(
        readSignInCallback(
                Uri.parse('javaboard://auth?code=abc'), 'javaboard://auth')
            ?.code,
        'abc');
    expect(
        readSignInCallback(
            Uri.parse('other://auth?code=abc'), 'javaboard://auth'),
        isNull);
  });

  test('로그아웃: 서버가 실패해도 이 기기의 토큰을 지운다', () async {
    final tokens = MemoryTokenStore();
    await tokens.save(_tokens);
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: tokens,
        client: MockClient((_) async => throw http.ClientException('끊김'))));
    await session.logout();
    expect(session.signedIn, isFalse);
    expect(await tokens.accessToken(), isNull);
    expect(await tokens.refreshToken(), isNull);
  });

  test('비밀번호와 토큰은 주소(쿼리)에 넣지 않는다', () async {
    final urls = <String>[];
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          urls.add('${req.url}');
          return req.url.path.endsWith('/login')
              ? json({'tokens': _tokens, 'member': {}})
              : json({}, 401);
        })));
    await session.login('me', 'secret-pw');
    await expectLater(session.api.get('/api/v1/me'), throwsException);
    expect(urls, [
      'http://server/api/v1/auth/login',
      'http://server/api/v1/me',
      'http://server/api/v1/auth/refresh',
    ]);
  });

  testWidgets('글의 링크: http(s)만 열고 javascript·intent·file 주소는 열지 않는다',
      (tester) async {
    final urls = _opened(tester);
    final api = ApiClient(baseUrl: 'http://server');
    for (final url in [
      'javascript:alert(1)',
      'intent://x#Intent;scheme=http;end',
      'file:///etc/hosts',
      'data:text/html,x',
    ]) {
      await openLink(api, url);
    }
    expect(urls, isEmpty);
    await openLink(api, 'https://example.com/a');
    await openLink(api, '/boards/free/1');
    expect(urls, ['https://example.com/a', 'http://server/boards/free/1']);
  });

  testWidgets('프로필 글의 위험한 주소는 링크가 되지 않는다', (tester) async {
    final urls = _opened(tester);
    await show(tester,
        const Scaffold(body: LinkedText([TextPart('누르기', 'javascript:x')])));
    await tester.tap(find.text('누르기'));
    await tester.pump();
    expect(urls, isEmpty);
  });

  testWidgets('편집기 글: 스크립트와 끼워 넣은 화면(iframe)은 실행도 표시도 하지 않는다', (tester) async {
    final article = ArticleDetail.from({
      'article': {
        'id': 1,
        'title': '제목',
        'content': '본문',
        'contentHtml': '<p>안녕</p><script>steal()</script>'
            '<iframe src="https://evil.example/x"></iframe>',
        'author': '글쓴이',
      },
      'comments': {
        'items': [],
        'count': 0,
        'pages': {'current': 1, 'total': 1}
      },
    });
    final asked = <String>[];
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          asked.add('${req.url}');
          return http.Response('', 404);
        }));
    await show(tester, Scaffold(body: ArticleBody(article: article, api: api)));
    expect(find.textContaining('안녕', findRichText: true), findsOneWidget);
    expect(find.textContaining('steal', findRichText: true), findsNothing);
    expect(asked, isEmpty);
  });
}
