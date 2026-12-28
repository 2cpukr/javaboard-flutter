import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

/// 앱 켜기: 서버 답을 기다리지 않고 첫 화면의 틀을 그리고, 답이 오는 대로 채웁니다.
void main() {
  /// 토큰이 저장된(지난번에 로그인한) 앱을 켭니다. [answer]가 null을 주면 [server]가 답합니다.
  Future<Session> start(WidgetTester tester, FakeServer server,
      {Future<http.Response?> Function(http.Request req)? answer}) async {
    phone(tester);
    final tokens = MemoryTokenStore();
    await tokens.save({'accessToken': 'old', 'refreshToken': 'r'});
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: tokens,
        client: MockClient((req) async {
          final given = await answer?.call(req);
          if (given != null) return given;
          if (req.url.path == '/api/v1/me') {
            server.asked.add('GET /api/v1/me');
            await server.wait?.call(req);
            return json({'nickname': '나'});
          }
          return server.handle(req);
        })));
    unawaited(session.start());
    await tester.pumpWidget(JavaboardApp(session: session));
    await tester.pump();
    return session;
  }

  testWidgets('답이 오기 전에 틀을 그리고, 로그인 안내를 미리 보이지 않는다', (tester) async {
    final server = FakeServer();
    final answer = Completer<void>();
    server.wait = (_) => answer.future;
    await start(tester, server);
    expect(find.text('javaboard'), findsOneWidget);
    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.bySemanticsLabel('불러오는 중'), findsOneWidget);
    await tester.tap(find.byTooltip('알림'));
    await tester.pump();
    expect(find.text('로그인'), findsNothing);
    await tester.tap(find.byTooltip('홈'));
    await tester.pump();

    answer.complete();
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('불러오는 중'), findsNothing);
    expect(find.text('글 제목 1'), findsOneWidget);
    expect(find.byTooltip('글쓰기'), findsOneWidget);
    for (final path in ['app', 'me', 'home', 'boards']) {
      expect(server.asked.where((a) => a == 'GET /api/v1/$path'), hasLength(1),
          reason: path);
    }
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('출석체크'), findsOneWidget);
  });

  testWidgets('저장된 로그인이 끝났으면 방문자로 다시 물어 글을 보인다', (tester) async {
    final server = FakeServer();
    final session = await start(tester, server, answer: (req) async {
      if (req.url.path == '/api/v1/auth/refresh') return json(null, 401);
      return req.headers.containsKey('Authorization') ? json(null, 401) : null;
    });
    await tester.pumpAndSettle();
    expect(session.signedIn, isFalse);
    expect(await session.api.tokens.refreshToken(), isNull);
    expect(find.text('글 제목 1'), findsOneWidget);
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.text('자유게시판'), findsWidgets);
  });

  testWidgets('서버에 닿지 못하면 알리고, 다시 시도하면 로그인까지 되살린다', (tester) async {
    final server = FakeServer();
    var offline = true;
    final session = await start(tester, server, answer: (_) async {
      if (offline) throw http.ClientException('no network');
      return null;
    });
    await tester.pumpAndSettle();
    expect(find.textContaining('서버에 연결하지 못했습니다.'), findsOneWidget);
    expect(find.text('아직 글이 없습니다.'), findsNothing);
    expect(await session.api.tokens.refreshToken(), 'r');

    offline = false;
    await tester.tap(find.text('다시 시도'));
    await tester.pumpAndSettle();
    expect(find.text('글 제목 1'), findsOneWidget);
    expect(session.signedIn, isTrue);
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('출석체크'), findsOneWidget);
  });

  testWidgets('서버가 답하지 않으면 20초 뒤에 그만 기다린다', (tester) async {
    final server = FakeServer()..wait = (_) => Completer<void>().future;
    await start(tester, server);
    await tester.pump(const Duration(seconds: 19));
    expect(find.text('다시 시도'), findsNothing);
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(find.text('다시 시도'), findsOneWidget);
    // 뒤따라 물은 것(팝업·배너)도 그만둡니다.
    await tester.pump(const Duration(seconds: 21));
  });
}
