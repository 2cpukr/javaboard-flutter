import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// 서버처럼: 로그인 유지 토큰은 한 번만 받아 주고(쓰면 바뀜), 새 접근 토큰만 통과.
class _Server {
  _Server({this.refreshStatus});

  final int? refreshStatus;
  var refreshes = 0;
  var valid = <String>{'r1'};
  var access = 'a2';

  Future<http.Response> handle(http.Request req) async {
    if (req.url.path == '/api/v1/auth/refresh') {
      refreshes++;
      await Future<void>.delayed(const Duration(milliseconds: 20));
      if (refreshStatus != null) return _json({}, refreshStatus!);
      final token = (jsonDecode(req.body) as Map)['refreshToken'];
      if (!valid.remove(token)) return _json({'detail': '로그인이 필요합니다.'}, 401);
      valid.add('r2');
      return _json({'accessToken': access, 'refreshToken': 'r2'});
    }
    await Future<void>.delayed(const Duration(milliseconds: 5));
    if (req.headers['Authorization'] != 'Bearer $access') {
      return _json({'detail': '로그인이 필요합니다.'}, 401);
    }
    return _json({'nickname': '앨리스'});
  }
}

Future<ApiClient> _signedIn(_Server server) async {
  final tokens = MemoryTokenStore();
  await tokens.save({'accessToken': 'a1', 'refreshToken': 'r1'});
  return ApiClient(
      baseUrl: 'http://server',
      client: MockClient(server.handle),
      tokens: tokens);
}

void main() {
  test('접근 토큰이 끝난 뒤 겹친 요청들은 갱신을 한 번만 하고 모두 성공', () async {
    final server = _Server();
    final api = await _signedIn(server);

    final answers = await Future.wait(
        [api.get('/api/v1/app'), api.get('/api/v1/me'), api.get('/api/v1/me')]);

    expect(answers, everyElement(containsPair('nickname', '앨리스')));
    expect(server.refreshes, 1);
    expect(await api.tokens.refreshToken(), 'r2');
  });

  test('갱신이 끝난 뒤 늦게 온 401은 다시 갱신하지 않고 새 토큰으로 다시 보냄', () async {
    final server = _Server();
    final api = await _signedIn(server);
    final slow = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          // 옛 토큰으로 보낸 이 요청의 401은 갱신이 끝난 뒤에 도착.
          if (req.headers['Authorization'] == 'Bearer a1') {
            await Future<void>.delayed(const Duration(milliseconds: 100));
          }
          return server.handle(req);
        }),
        tokens: api.tokens);

    final late = slow.get('/api/v1/me');
    await api.get('/api/v1/app');
    expect(await late, containsPair('nickname', '앨리스'));
    expect(server.refreshes, 1);
  });

  test('서버 오류·점검이면 토큰을 지우지 않고, 거절(401)이면 지움', () async {
    for (final status in [500, 502, 503]) {
      final api = await _signedIn(_Server(refreshStatus: status));
      await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiException>()));
      expect(await api.tokens.refreshToken(), 'r1', reason: '$status');
    }
    final rejected = await _signedIn(_Server(refreshStatus: 401));
    await expectLater(rejected.get('/api/v1/me'), throwsA(isA<ApiException>()));
    expect(await rejected.tokens.refreshToken(), isNull);
  });

  test('앱을 켤 때 서버가 점검 중이면 로그인 정보를 지우지 않음', () async {
    final api = await _signedIn(_Server(refreshStatus: 503));
    final session = Session(api);

    await session.restore();

    expect(session.signedIn, isFalse);
    expect(await api.tokens.refreshToken(), 'r1');
  });

  group('끝난 것을 아는 접근 토큰', () {
    /// 처음 답을 받은 뒤 접근 토큰이 끝난 앱. 보낸 요청을 [sent]에 남깁니다.
    Future<ApiClient> ended(_Server server, List<String> sent) async {
      final tokens = _EndedTokens();
      await tokens.save({'accessToken': 'a1', 'refreshToken': 'r1'});
      final api = ApiClient(
          baseUrl: 'http://server',
          tokens: tokens,
          client: MockClient((req) async {
            sent.add('${req.url.path} ${req.headers['Authorization']}');
            return req.url.path == '/first'
                ? _json({})
                : await server.handle(req);
          }));
      await api.get('/first');
      sent.clear();
      return api;
    }

    test('겹친 요청도 올리기도, 먼저 한 번 새로 받고 새 토큰으로 한 번만 보낸다', () async {
      final sent = <String>[];
      final server = _Server();
      final api = await ended(server, sent);
      await Future.wait([
        api.get('/api/v1/me'),
        api.getBytes('/photo'),
        api.upload('/upload', 'file', [1, 2, 3], 'a.png'),
      ]);
      expect(sent.first, '/api/v1/auth/refresh null');
      expect(sent.skip(1).toSet(), {
        '/api/v1/me Bearer a2',
        '/photo Bearer a2',
        '/upload Bearer a2',
      });
      expect(sent, hasLength(4));
    });

    test('로그인이 끝났으면 방문자로 묻는다', () async {
      final sent = <String>[];
      final api = await ended(_Server(refreshStatus: 401), sent);
      var signedOut = false;
      api.onSignedOut = () => signedOut = true;
      await expectLater(api.get('/api/v1/me'), throwsA(isA<ApiException>()));
      expect(signedOut, isTrue);
      expect(sent, ['/api/v1/auth/refresh null', '/api/v1/me null']);
    });

    test('다른 사이트의 사진을 받을 때는 새로 받지 않는다', () async {
      final sent = <String>[];
      final api = await ended(_Server(), sent);
      await expectLater(
          api.getBytes('http://other/a.png'), throwsA(isA<ApiException>()));
      expect(sent, ['/a.png null']);
    });
  });

  test('접근 토큰이 끝나는 때를 두고, 폰의 시계가 틀려 이미 끝나 보이면 모르는 것으로 둔다', () async {
    final now = DateTime.now().toUtc();
    final tokens = MemoryTokenStore();
    Future<DateTime?> saved(DateTime? until) async {
      await tokens.save({
        'accessToken': 'a',
        'refreshToken': 'r',
        'accessTokenExpiresAt': until?.toIso8601String(),
      });
      return tokens.accessUntil();
    }

    final later = now.add(const Duration(minutes: 30));
    expect(await saved(later), later);
    expect(await saved(now.subtract(const Duration(hours: 1))), isNull);
    expect(await saved(later), later);
    expect(await saved(null), isNull);
    await saved(later);
    await tokens.clear();
    expect(await tokens.accessUntil(), isNull);
  });
}

/// 처음 받은 접근 토큰(a1)이 이미 끝난 저장소.
class _EndedTokens extends MemoryTokenStore {
  @override
  Future<DateTime?> accessUntil() async => await accessToken() == 'a1'
      ? DateTime.now().subtract(const Duration(minutes: 1))
      : null;
}
