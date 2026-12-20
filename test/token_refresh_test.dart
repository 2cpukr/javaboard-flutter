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
}
