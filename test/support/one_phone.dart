import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/kept_files.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/home/site_popups.dart';
import 'package:javaboard_app/javaboard_app.dart';

import 'fake_server.dart';

/// 앱을 껐다 켜도 로그인과 기기에 둔 답이 남는 폰 하나.
class OnePhone {
  OnePhone(this._tester) {
    phone(_tester);
    final before = KeptFiles.open;
    KeptFiles.open = (space) => kept[space] ??= MemoryFiles();
    addTearDown(() => KeptFiles.open = before);
    SitePopups.store = MemoryHiddenPopups();
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
  }

  final WidgetTester _tester;
  final tokens = MemoryTokenStore();
  final kept = <String, KeptFiles>{};

  /// 로그인에 따라 다른 답을 두는 칸의 파일 이름들.
  Iterable<String> get mine =>
      (kept['login'] as MemoryFiles?)?.files.keys ?? const [];

  Future<void> logIn() =>
      tokens.save({'accessToken': 'a', 'refreshToken': 'r'});

  /// 앱을 켭니다. [answer]가 null을 주면 [server]가 답하고, [home]·[app]·[banners]는 그 주소의 답입니다.
  Future<Session> open(FakeServer server,
      {FutureOr<http.Response?> Function(http.Request req)? answer,
      Object? home,
      Object? app,
      Object? banners,
      bool settle = true}) async {
    await close();
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: tokens,
        client: MockClient((req) async {
          final given = await answer?.call(req);
          if (given != null) return given;
          final fixed = switch (req.url.path) {
            '/api/v1/home' => home,
            '/api/v1/app' => app,
            '/api/v1/banners' => banners,
            '/api/v1/me' => {'nickname': '나'},
            _ => null,
          };
          if (fixed == null) return server.handle(req);
          await server.wait?.call(req);
          return json(fixed);
        })));
    unawaited(session.start());
    await _tester.pumpWidget(JavaboardApp(session: session));
    if (settle) {
      await _tester.pumpAndSettle();
    } else {
      // 기기에서 읽는 것까지.
      await _tester.pump();
      await _tester.pump();
    }
    return session;
  }

  Future<void> close() => _tester.pumpWidget(const SizedBox());
}
