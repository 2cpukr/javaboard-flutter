import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/auth/social_login.dart';
import 'package:javaboard_app/board/article_body.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/hidden_notices.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';

const _tokens = {'accessToken': 'a', 'refreshToken': 'r'};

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

  test('연결하지 못한 까닭(영어와 서버 주소)은 보이지 않는다', () async {
    for (final reason in <Exception>[
      http.ClientException('Connection closed', Uri.parse('http://server/a')),
      const SocketException('Connection reset by peer', port: 443),
      const HandshakeException('CERTIFICATE_VERIFY_FAILED'),
    ]) {
      final api = ApiClient(
          baseUrl: 'http://server',
          client: MockClient((_) async => throw reason));
      await expectLater(
          api.get('/a'),
          throwsA(isA<ApiException>().having((e) => '$e', '보이는 말',
              '서버에 연결하지 못했습니다.\n인터넷 연결을 확인하고 다시 시도해 주세요.')),
          reason: '$reason');
    }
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
          return req.method == 'POST' && !req.url.path.endsWith('/refresh')
              ? json({'tokens': _tokens, 'member': {}})
              : json({}, 401);
        })));
    await session.login('me', 'secret-pw');
    final social = SocialSignup(
        const {'ticket': 'secret', 'verifier': 'secret'},
        const {'provider': '카카오'});
    await session.socialLink(social, 'secret-pw');
    await session.register({'password': 'secret-pw'}, social: social);
    await session.socialExchange('secret', 'secret');
    await expectLater(session.api.get('/api/v1/me'), throwsException);
    expect(urls, [
      for (final path in [
        'auth/login',
        'auth/social/link',
        'auth/social/register',
        'auth/social/exchange',
        'me',
        'auth/refresh',
      ])
        'http://server/api/v1/$path'
    ]);
  });

  testWidgets('글의 링크: http(s)만 열고 javascript·intent·file 주소는 열지 않는다',
      (tester) async {
    final urls = openedLinks(tester);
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
    final urls = openedLinks(tester);
    await show(tester,
        const Scaffold(body: LinkedText([TextPart('누르기', 'javascript:x')])));
    await tester.tap(find.text('누르기'));
    await tester.pump();
    expect(urls, isEmpty);
  });

  testWidgets('숨긴 공지가 무엇인지 서버로 보내지 않는다', (tester) async {
    phone(tester);
    HiddenNotices.store = MemoryValue();
    final asked = <String>[], sent = <String>[];
    final session = await sessionWith({}, asked: asked, sent: sent);
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    asked.clear();
    await tester.tap(find.byTooltip('공지 숨기기'));
    await tester.pumpAndSettle();
    expect([...asked, ...sent], isEmpty);
    // 당겨서 다시 받을 때도.
    await tester.fling(find.byType(ListView), const Offset(0, 400), 1000);
    await tester.pumpAndSettle();
    expect(
        asked,
        containsAll([
          '/api/v1/banners?slot=BOARD_TOP',
          '/api/v1/boards/free/articles?page=1'
        ]));
    // 이어 받는 쪽이 더 있어도 쪽 번호 말고는 보내지 않습니다.
    expect(
        asked.where((a) => a.contains('/articles')),
        everyElement(
            matches(RegExp(r'^/api/v1/boards/free/articles\?page=\d+$'))));
    expect(sent, isEmpty);
  });

  test('댓글에 쓴 위험한 주소는 링크가 되지 않는다', () {
    List<String> links(String text) =>
        linkParts(text).map((part) => part.href).nonNulls.toList();
    for (final text in [
      'javascript:alert(1)',
      'intent://x#Intent;scheme=https;end',
      'data:text/html,<script>alert(1)</script>',
      'file:///etc/hosts',
      'https://',
    ]) {
      expect(links(text), isEmpty, reason: text);
    }
    // 속에 든 http(s) 주소만 링크이고, 태그나 따옴표에서 끊깁니다.
    expect(links('javascript:x//https://a.kr/"onclick="x'), ['https://a.kr/']);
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
