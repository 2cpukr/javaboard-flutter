import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/auth/session.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/notification/notification_settings_screen.dart';
import 'package:javaboard_app/notification/push_alerts.dart';
import 'package:javaboard_app/notification/push_config.dart';
import 'package:javaboard_app/notification/push_device.dart';
import 'package:javaboard_app/notification/push_switch.dart';

import '../support/fake_server.dart' show comeBack, leaveApp;

class _FakePhone implements PushDevice {
  bool allows = true;
  int asked = 0;
  int dropped = 0;
  PushMessage? launched;
  final tokens = StreamController<String>.broadcast();
  final shown = StreamController<PushMessage>.broadcast();
  final tapped = StreamController<PushMessage>.broadcast();

  @override
  Future<void> start() async {}
  @override
  Future<bool> askPermission() async {
    asked++;
    return allows;
  }

  @override
  Future<String?> token() async => 'phone-1';
  @override
  Stream<String> get newTokens => tokens.stream;
  @override
  Future<void> dropToken() async => dropped++;
  @override
  Stream<PushMessage> get arrived => shown.stream;
  @override
  Stream<PushMessage> get opened => tapped.stream;
  @override
  Future<PushMessage?> launchedBy() async => launched;
}

/// 기능: 푸시 알림을 등록하고, 켜고 끄고, 누르면 그 글을 엽니다.
void main() {
  late List<String> sent;
  late _FakePhone phone;
  var available = true;
  var enabled = true;
  List<Map<String, Object?>>? kinds;

  /// 주면 켜져 있는지 묻는 답이 이때까지 늦게 옵니다(값은 물은 때의 것).
  Completer<void>? slow;

  setUp(() {
    slow = null;
    sent = [];
    phone = _FakePhone();
    available = true;
    enabled = true;
    kinds = [
      for (final (id, label) in [
        ('COMMENTS', '글과 댓글'),
        ('SITE_NEWS', '사이트 소식'),
        ('AI_APPS', 'AI 앱')
      ])
        {
          'id': id,
          'label': label,
          'description': '',
          'on': true,
          'choosable': id != 'AI_APPS'
        }
    ];
  });

  Future<Session> open({bool signedIn = true}) async {
    http.Response json(Object body, [int status = 200]) =>
        http.Response(jsonEncode(body), status,
            headers: {'content-type': 'application/json; charset=utf-8'});
    final tokens = MemoryTokenStore();
    if (signedIn) await tokens.save({'accessToken': 'a', 'refreshToken': 'r'});
    final session = Session(ApiClient(
        baseUrl: 'http://test',
        tokens: tokens,
        client: MockClient((request) async {
          final path = request.url.path;
          if (request.method != 'GET') {
            sent.add('${request.method} $path ${request.body}');
          } else if (path == '/api/v1/me/push') {
            final now = json({
              'available': available,
              'enabled': enabled,
              'registered': false
            });
            await slow?.future;
            return now;
          }
          return switch (path) {
            '/api/v1/me' => json({'nickname': '나'}),
            '/api/v1/me/profile' => json({
                'profile': {'nickname': '나'}
              }),
            '/api/v1/notifications/5/open' => json({
                'kind': 'ARTICLE',
                'boardCode': 'free',
                'articleId': 12,
              }),
            '/api/v1/boards' => json(const []),
            '/api/v1/me/push/groups' when kinds != null => json(kinds!),
            _ when request.method == 'GET' => json(const {'detail': '없음'}, 404),
            _ => http.Response('', 204),
          };
        })));
    session.push = PushAlerts(session, phone);
    await session.start();
    await session.push!.start();
    return session;
  }

  test('로그인한 폰의 토큰을 등록하고, 바뀌면 다시 등록한다', () async {
    await open();
    expect(sent, ['PUT /api/v1/me/push/token {"token":"phone-1"}']);
    phone.tokens.add('phone-2');
    await pumpEventQueue();
    expect(sent.last, 'PUT /api/v1/me/push/token {"token":"phone-2"}');
  });

  test('로그인하지 않았거나, 서버가 푸시를 안 보내거나, 회원이 껐으면 권한을 묻지 않는다', () async {
    await open(signedIn: false);
    available = false;
    await open();
    available = true;
    enabled = false;
    await open();
    expect(phone.asked, 0);
    expect(sent, isEmpty);
  });

  test('폰에서 알림을 막으면 토큰을 보내지 않는다', () async {
    phone.allows = false;
    final session = await open();
    expect(sent, isEmpty);
    expect(session.push!.allowed, isFalse);
  });

  test('로그아웃하면 이 폰의 토큰을 버린다', () async {
    final session = await open();
    await session.logout();
    await pumpEventQueue();
    expect(phone.dropped, 1);
    phone.tokens.add('phone-3');
    await pumpEventQueue();
    expect(sent.where((s) => s.contains('phone-3')), isEmpty);
  });

  testWidgets('마이페이지에서 끄고 켠다. 서버가 못 보내면 칸이 없다', (tester) async {
    final session = (await tester.runAsync(open))!;
    Widget page(Session session) =>
        MaterialApp(home: Scaffold(body: PushSwitch(push: session.push!)));
    await tester.pumpWidget(page(session));
    await tester.tap(find.text('푸시 알림'));
    await tester.pumpAndSettle();
    expect(sent.last, 'PUT /api/v1/me/push {"enabled":false}');
    phone.allows = false;
    await tester.tap(find.text('푸시 알림'));
    await tester.pumpAndSettle();
    expect(sent.last, 'PUT /api/v1/me/push {"enabled":true}');
    expect(find.textContaining('폰 설정에서'), findsOneWidget);

    available = false;
    final other = (await tester.runAsync(open))!;
    await tester.pumpWidget(page(other));
    expect(find.text('푸시 알림'), findsNothing);
  });

  testWidgets('알림 설정에서 종류를 하나씩 켜고 끈다. 끌 수 없는 것은 움직이지 않는다', (tester) async {
    final session = (await tester.runAsync(open))!;
    await tester.pumpWidget(
        MaterialApp(home: HomeShell(session: session, initialTab: 4)));
    await tester.pumpAndSettle();
    await tester.tap(find.text('알림 설정'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SwitchListTile, '푸시 알림'), findsOneWidget);
    await tester.tap(find.text('사이트 소식'));
    await tester.pumpAndSettle();
    expect(sent.last, 'PUT /api/v1/me/push/groups/SITE_NEWS {"enabled":false}');
    bool on(String label) => tester
        .widget<SwitchListTile>(find.widgetWithText(SwitchListTile, label))
        .value;
    expect(on('사이트 소식'), isFalse);
    expect(on('글과 댓글'), isTrue);
    final count = sent.length;
    await tester.tap(find.text('AI 앱 (끌 수 없음)'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(count));
  });

  testWidgets('종류를 고를 수 없는 옛 서버에서는 푸시 스위치만 보인다', (tester) async {
    kinds = null;
    final session = (await tester.runAsync(open))!;
    await tester.pumpWidget(MaterialApp(
        home:
            NotificationSettingsScreen(api: session.api, push: session.push!)));
    await tester.pumpAndSettle();
    expect(find.byType(SwitchListTile), findsOneWidget);
    expect(find.text('알려 줄 종류'), findsNothing);
  });

  testWidgets('웹이나 다른 폰에서 켜고 끈 것은, 앱으로 돌아오거나 마이페이지를 다시 열면 스위치에 보인다',
      (tester) async {
    final session = (await tester.runAsync(open))!;
    await tester.pumpWidget(
        MaterialApp(home: HomeShell(session: session, initialTab: 4)));
    await tester.pumpAndSettle();
    bool on() => session.push!.enabled;
    expect(on(), isTrue);

    await leaveApp(tester);
    enabled = false;
    await comeBack(tester);
    expect(on(), isFalse);

    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    enabled = true;
    sent.clear();
    await tester.tap(find.byTooltip('마이페이지'));
    await tester.pumpAndSettle();
    expect(on(), isTrue);
    // 다른 곳에서 켰으면 이 폰도 받게 등록합니다.
    expect(sent, ['PUT /api/v1/me/push/token {"token":"phone-1"}']);
  });

  test('스위치를 누르기 전에 물은 답이 늦게 와도 누른 대로 남는다', () async {
    final push = (await open()).push!;
    final answer = slow = Completer<void>();
    final renewed = push.renew();
    await push.enable(false);
    answer.complete();
    await renewed;
    expect(push.enabled, isFalse);
  });

  testWidgets('앱을 보고 있을 때 온 푸시는 아래에 알리고, 누르면 읽음으로 바꿔 연다', (tester) async {
    final session = (await tester.runAsync(open))!;
    await tester.pumpWidget(MaterialApp(home: HomeShell(session: session)));
    await tester.pumpAndSettle();
    phone.shown.add(const PushMessage(
        title: '새 댓글', body: '철수님이 댓글을 남겼습니다.', data: {'notificationId': '5'}));
    await tester.pumpAndSettle();
    expect(find.textContaining('철수님이'), findsOneWidget);
    await tester.tap(find.text('보기'));
    await tester.pumpAndSettle();
    // 앱을 켤 때의 준비(session.started)는 진짜 시간에서 끝납니다.
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(sent.last, startsWith('POST /api/v1/notifications/5/open'));
  });

  testWidgets('꺼진 앱을 푸시로 켜도 그 글을 연다', (tester) async {
    phone.launched = const PushMessage(data: {'notificationId': '5'});
    final session = (await tester.runAsync(open))!;
    await tester.pumpWidget(MaterialApp(home: HomeShell(session: session)));
    await tester.pumpAndSettle();
    // 앱을 켤 때의 준비(session.started)는 진짜 시간에서 끝납니다.
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(sent.last, startsWith('POST /api/v1/notifications/5/open'));
  });

  test('Firebase 값이 없으면 푸시 없는 앱이다', () {
    expect(const PushConfig().android, isFalse);
    expect(const PushConfig().ios, isFalse);
    expect(FirebasePush.of(const PushConfig()), isNull);
  });
}
