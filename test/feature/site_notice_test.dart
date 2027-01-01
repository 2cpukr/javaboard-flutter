import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/recent_answers.dart';
import 'package:javaboard_app/home/site_banners.dart';
import 'package:javaboard_app/home/site_popups.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart' show json, MemoryHiddenPopups;

/// 요청을 "METHOD 경로?쿼리"로 [log]에 남기는 세션(로그인하지 않음).
Session _session(List<String> log, Object? Function(http.Request) get) =>
    Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          log.add('${req.method} ${req.url.path}'
              '${req.url.hasQuery ? '?${req.url.query}' : ''}');
          if (req.method != 'GET') return json(null, 204);
          if (req.url.path.startsWith('/site-images/')) {
            return http.Response.bytes(const [], 404);
          }
          return json(get(req));
        })));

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
    SitePopups.store = MemoryHiddenPopups();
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
                  'clickUrl': null,
                  'paid': true
                },
              ],
              'seenPath': '/go/seen',
            });
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SiteBanners(session: session, slot: 'HOME_TOP'))));
    await tester.pumpAndSettle();
    expect(log.first, 'GET /api/v1/banners?slot=HOME_TOP');
    expect(log, contains('POST /go/seen?i=3-HOME_TOP,5-HOME_TOP'));
    expect(find.byType(InkWell), findsNWidgets(2));
    expect(find.text('광고'), findsOneWidget, reason: '돈을 받은 배너에만');
  });

  testWidgets('배너: 새로 고치거나 5분 지나 앱으로 돌아오면 새로 받고, 없어진 배너는 지운다', (tester) async {
    SitePopups.store = MemoryHiddenPopups();
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final log = <String>[];
    var ids = [3];
    final session = _session(
        log,
        (_) => {
              'banners': [
                for (final id in ids)
                  {
                    'id': id,
                    'imageUrl': '/site-images/$id.png',
                    'alt': '배너 $id'
                  }
              ],
              'seenPath': '/go/seen',
            });
    final reload = ValueNotifier(0);
    addTearDown(reload.dispose);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SiteBanners(
                session: session, slot: 'HOME_TOP', reload: reload))));
    await tester.pumpAndSettle();
    expect(find.byType(InkWell), findsOneWidget);

    ids = [3, 5];
    reload.value++;
    await tester.pumpAndSettle();
    expect(find.byType(InkWell), findsNWidgets(2));
    // 이미 센 배너는 다시 알리지 않습니다.
    expect(log.where((line) => line.startsWith('POST')),
        ['POST /go/seen?i=3-HOME_TOP', 'POST /go/seen?i=5-HOME_TOP']);

    ids = [];
    Future<void> comeBack() async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    // 5분 안에 돌아오면 다시 묻지 않습니다.
    await comeBack();
    expect(find.byType(InkWell), findsNWidgets(2));
    expect(log.where((line) => line.startsWith('GET /api/')), hasLength(2));

    final keepFor = RecentAnswers.keepFor;
    RecentAnswers.keepFor = Duration.zero;
    addTearDown(() => RecentAnswers.keepFor = keepFor);
    await comeBack();
    expect(find.byType(InkWell), findsNothing);
    expect(log.where((line) => line.startsWith('GET /api/')), hasLength(3));
  });

  testWidgets('배너: 노출을 이 기기에서 하루에 한 번만 알린다', (tester) async {
    SitePopups.store = MemoryHiddenPopups();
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
    Future<void> visit(DateTime now, {String slot = 'HOME_TOP'}) async {
      await tester.pumpWidget(MaterialApp(
          home: Scaffold(
              body: SiteBanners(
                  key: UniqueKey(), session: session, slot: slot, now: now))));
      await tester.pumpAndSettle();
      tester.widget<InkWell>(find.byType(InkWell)).onTap!();
      await tester.pumpAndSettle();
    }

    await visit(DateTime(2026, 12, 21, 10));
    await visit(DateTime(2026, 12, 21, 23));
    expect(log.where((line) => line.startsWith('POST')),
        ['POST /go/seen?i=3-HOME_TOP']);
    expect(opened, ['http://server/go/3', 'http://server/go/3']);

    await visit(DateTime(2026, 12, 22, 0, 1));
    expect(log.where((line) => line.startsWith('POST')).length, 2);

    // 같은 배너가 다른 위치에도 나오면 그 위치로 따로 알립니다.
    await visit(DateTime(2026, 12, 22, 0, 2), slot: 'BOARD_TOP');
    expect(log.where((line) => line.startsWith('POST')).last,
        'POST /go/seen?i=3-BOARD_TOP');
  });

  test('보았다고 알리기: 표시가 없으면 받은 표시로 한 번 더 알리고, 그 뒤에는 그 표시로 알린다', () async {
    final marks = <String?>[];
    var today = 'mark-1';
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          final mark = req.headers['X-Daily-Mark'];
          marks.add(mark);
          return mark == today
              ? http.Response('', 204)
              : http.Response('', 202, headers: {'x-daily-mark': today});
        }));
    await api.report('/go/seen?i=3');
    await api.report('/popups/7/seen');
    expect(marks, [null, 'mark-1', 'mark-1']);

    // 하루가 바뀌어 표시가 낡으면 새 표시를 받아 한 번만 더 알린다.
    today = 'mark-2';
    await api.report('/go/seen?i=3');
    expect(marks.skip(3), ['mark-1', 'mark-2']);
  });

  test('보았다고 알리기: 표시를 주지 않는 서버에는 두 번까지만 보낸다', () async {
    var sent = 0;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent++;
          return http.Response('', 202);
        }));
    await api.report('/go/seen?i=3');
    expect(sent, 2);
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
    final hidden = MemoryHiddenPopups();
    SitePopups.store = hidden;
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final log = <String>[];
    var key = '7';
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
    expect(hidden.values['7'], DateTime(2026, 12, 22).millisecondsSinceEpoch);

    // 같은 날에는 다시 띄우지 않고, 다음 날이나 다른 팝업은 띄운다.
    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsNothing);
    SitePopups.show(context, session,
        home: true, now: DateTime(2026, 12, 22, 0, 1));
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsOneWidget);
    await tester.tap(find.text('닫기'));
    await tester.pumpAndSettle();
    key = '8';
    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    expect(find.text('점검 안내입니다'), findsOneWidget);
  });

  testWidgets('팝업: 바깥을 눌러 닫아도 체크한 "보지 않기"를 지키고, 글 안의 링크도 센다', (tester) async {
    final hidden = MemoryHiddenPopups();
    SitePopups.store = hidden;
    addTearDown(() => SitePopups.store = DeviceHiddenPopups());
    final opened = _openedLinks(tester);
    final log = <String>[];
    final session = _session(
        log,
        (_) => {
              'popups': [
                {
                  'id': 7,
                  'key': '7',
                  'html': '<p><a href="/boards/event/1">행사 보기</a></p>',
                  'text': '행사 보기',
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
    Future<void> closeOutside() async {
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);
    }

    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    await tester.tapOnText(find.textRange.ofSubstring('행사 보기'));
    await tester.pumpAndSettle();
    expect(opened, ['http://server/boards/event/1']);
    expect(log.last, 'POST /popups/7/clicked');
    await closeOutside();
    expect(hidden.values['7'], isNull);

    SitePopups.show(context, session, home: true, now: now);
    await tester.pumpAndSettle();
    await tester.tap(find.text('오늘 하루 보지 않기'));
    await tester.pump();
    await closeOutside();
    expect(log.last, 'POST /popups/7/hidden');
    expect(hidden.values['7'], DateTime(2026, 12, 22).millisecondsSinceEpoch);
  });

  testWidgets('팝업: 노출·보지 않기를 이 기기에서 하루에 한 번만 알린다', (tester) async {
    SitePopups.store = MemoryHiddenPopups();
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
                  'key': '${version++}', // 숨긴 뒤에도 다시 띄워 세는 규칙만 봄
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
    // 클릭은 링크를 여는 브라우저를 보고 서버가 하루 한 번만 셉니다.
    expect(opened,
        ['http://server/popups/7/click', 'http://server/popups/7/click']);

    await visit(DateTime(2026, 12, 22, 0, 1));
    expect(log.where((line) => line.startsWith('POST')).length, 4);
  });
}
