import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/site_banners.dart';
import 'package:javaboard_app/widgets/site_popups.dart';

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// 요청을 "METHOD 경로?쿼리"로 [log]에 남기는 세션(로그인하지 않음).
Session _session(List<String> log, Object? Function(http.Request) get) =>
    Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          log.add('${req.method} ${req.url.path}'
              '${req.url.hasQuery ? '?${req.url.query}' : ''}');
          if (req.method != 'GET') return _json(null, 204);
          if (req.url.path.startsWith('/site-images/')) {
            return http.Response.bytes(const [], 404);
          }
          return _json(get(req));
        })));

class _MemoryHidden implements HiddenPopups {
  final values = <String, int>{};

  @override
  Future<int?> until(String key) async => values[key];

  @override
  Future<void> hide(String key, int until) async => values[key] = until;
}

/// 바깥 브라우저로 연 주소가 차례로 담깁니다.
List<String> _openedLinks(WidgetTester tester) {
  final opened = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(channel, (call) async {
    if (call.method == 'launch') {
      opened.add('${(call.arguments as Map)['url']}');
    }
    return true;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
  return opened;
}

void main() {
  testWidgets('배너: 그 위치의 배너를 받아 보이고, 보였다고 한 번 알린다', (tester) async {
    SitePopups.store = _MemoryHidden();
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final log = <String>[];
    final session = _session(
        log,
        (_) => {
              'banners': [
                {
                  'id': 3,
                  'imageUrl': '/site-images/a.png',
                  'alt': '할인 안내',
                  'clickUrl': '/go/3'
                },
                {
                  'id': 5,
                  'imageUrl': '/site-images/b.png',
                  'alt': '정모',
                  'clickUrl': null
                },
              ],
              'seenPath': '/go/seen',
            });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SiteBanners(session: session, slot: 'HOME_TOP'))));
    await tester.pumpAndSettle();
    expect(log.first, 'GET /api/v1/banners?slot=HOME_TOP');
    expect(log, contains('POST /go/seen?i=3,5'));
    expect(find.byType(InkWell), findsNWidgets(2));
  });

  testWidgets('배너: 노출·클릭을 이 기기에서 하루에 한 번만 센다', (tester) async {
    SitePopups.store = _MemoryHidden();
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final opened = _openedLinks(tester);
    final log = <String>[];
    final session = _session(
        log,
        (_) => {
              'banners': [
                {'id': 3, 'imageUrl': '/site-images/a.png', 'clickUrl': '/go/3'}
              ],
              'seenPath': '/go/seen',
            });
    Future<void> visit(DateTime now) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SiteBanners(
                  key: UniqueKey(),
                  session: session,
                  slot: 'HOME_TOP',
                  now: now))));
      await tester.pumpAndSettle();
      tester.widget<InkWell>(find.byType(InkWell)).onTap!();
      await tester.pumpAndSettle();
    }

    await visit(DateTime(2026, 12, 21, 10));
    await visit(DateTime(2026, 12, 21, 23));
    expect(log.where((line) => line.startsWith('POST')), ['POST /go/seen?i=3']);
    expect(opened, ['http://server/go/3', 'http://server/go/3?again=true']);

    await visit(DateTime(2026, 12, 22, 0, 1));
    expect(log.where((line) => line.startsWith('POST')).length, 2);
    expect(opened.last, 'http://server/go/3');
  });

  testWidgets('배너가 없으면 아무것도 그리지 않고 알리지도 않는다', (tester) async {
    final log = <String>[];
    final session =
        _session(log, (_) => {'banners': [], 'seenPath': '/go/seen'});
    await tester.pumpWidget(MaterialApp(
        home:
            Scaffold(body: SiteBanners(session: session, slot: 'BOARD_TOP'))));
    await tester.pumpAndSettle();
    expect(log, ['GET /api/v1/banners?slot=BOARD_TOP']);
    expect(find.byType(InkWell), findsNothing);
  });

  testWidgets('팝업: 띄우고 알리며, 보지 않기를 고르면 그날은 다시 띄우지 않는다', (tester) async {
    final hidden = _MemoryHidden();
    SitePopups.store = hidden;
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final log = <String>[];
    var key = '7-100';
    final session = _session(
        log,
        (_) => {
              'popups': [
                {
                  'id': 7,
                  'key': key,
                  'name': '점검',
                  'html': null,
                  'text': '점검 안내입니다',
                  'clickUrl': null,
                  'hideDays': 1,
                  'hideLabel': '오늘 하루 보지 않기',
                  'reportPath': '/popups/7',
                }
              ]
            });
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      context = c;
      return const Scaffold();
    })));
    final now = DateTime(2026, 12, 21, 10);

    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsOneWidget);
    expect(log, ['GET /api/v1/popups?home=true', 'POST /popups/7/seen']);
    await tester.tap(find.text('오늘 하루 보지 않기'));
    await tester.pump();
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    expect(log.last, 'POST /popups/7/hidden');
    expect(
        hidden.values['7-100'], DateTime(2026, 12, 22).millisecondsSinceEpoch);

    // 같은 날에는 다시 띄우지 않고, 다음 날이나 팝업을 고친 뒤에는 다시 띄운다.
    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsNothing);
    SitePopups.show(context, session,
        home: true, now: DateTime(2026, 12, 22, 0, 1));
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    key = '7-200';
    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsOneWidget);
  });

  testWidgets('팝업: 노출·클릭·보지 않기를 이 기기에서 하루에 한 번만 알린다', (tester) async {
    SitePopups.store = _MemoryHidden();
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final opened = _openedLinks(tester);
    final log = <String>[];
    var version = 100;
    final session = _session(
        log,
        (_) => {
              'popups': [
                {
                  'id': 7,
                  'key': '7-${version++}', // 고친 팝업도 통계에서는 같은 팝업
                  'text': '행사 안내',
                  'clickUrl': '/popups/7/click',
                  'hideDays': 1,
                  'hideLabel': '오늘 하루 보지 않기',
                  'reportPath': '/popups/7',
                }
              ]
            });
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (c) {
      context = c;
      return const Scaffold();
    })));
    Future<void> visit(DateTime now) async {
      SitePopups.show(context, session, home: true, now: now);
      await tester.pumpAndSettle();
      await tester.tap(find.text('자세히 보기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('오늘 하루 보지 않기'));
      await tester.pump();
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();
    }

    await visit(DateTime(2026, 12, 21, 10));
    await visit(DateTime(2026, 12, 21, 23));
    expect(log.where((line) => line.startsWith('POST')),
        ['POST /popups/7/seen', 'POST /popups/7/hidden']);
    expect(opened, [
      'http://server/popups/7/click',
      'http://server/popups/7/click?again=true',
    ]);

    await visit(DateTime(2026, 12, 22, 0, 1));
    expect(log.where((line) => line.startsWith('POST')).length, 4);
    expect(opened.last, 'http://server/popups/7/click');
  });
}
