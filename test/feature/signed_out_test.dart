import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/home_shell.dart';

import '../support/fake_server.dart';

/// 로그인한 뒤 서버에서 로그인이 끊긴 세션을 만듭니다. [refresh]는 로그인 유지 토큰을 보냈을 때의 답.
Future<(Session, void Function())> _session({int refresh = 401}) async {
  final server = FakeServer();
  var cut = false;
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async => !cut
          ? server.handle(req)
          : json({'detail': '로그인이 필요합니다.'},
              req.url.path == '/api/v1/auth/refresh' ? refresh : 401)),
      tokens: MemoryTokenStore()));
  await session.login('me', 'pw');
  return (session, () => cut = true);
}

void main() {
  test('서버가 로그인을 끊으면 한 번 알리고 로그아웃 상태가 된다', () async {
    final (session, cut) = await _session();
    var told = 0;
    session.addListener(() => told++);
    cut();

    await Future.wait([
      for (final path in ['/api/v1/me', '/api/v1/notifications'])
        expectLater(session.api.get(path), throwsA(isA<ApiException>()))
    ]);

    expect(session.signedIn, isFalse);
    expect(told, 1);
    expect(await session.api.tokens.refreshToken(), isNull);
  });

  test('서버 오류나 점검이면 로그인은 그대로', () async {
    final (session, cut) = await _session(refresh: 503);
    cut();
    await expectLater(
        session.api.get('/api/v1/me'), throwsA(isA<ApiException>()));
    expect(session.signedIn, isTrue);
  });

  testWidgets('끊기면 열려 있던 내 정보가 로그인 안내로 바뀐다', (tester) async {
    late Session session;
    late void Function() cut;
    await tester.runAsync(() async => (session, cut) = await _session());
    await tester.pumpWidget(
        MaterialApp(home: HomeShell(session: session, initialTab: 4)));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 내 글·포인트·계정 정보를 볼 수 있어요.'), findsNothing);

    cut();
    await tester.runAsync(
        () => session.api.get('/api/v1/me').catchError((Object _) => null));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 내 글·포인트·계정 정보를 볼 수 있어요.'), findsOneWidget);
  });
}
