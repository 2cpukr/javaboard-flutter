import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/home/new_version_bar.dart';

import '../support/fake_server.dart';

/// 홈 탭의 맨 위에서 내려오는 새 버전 안내.
void main() {
  const text = '새 버전이 나왔어요';
  late MemoryValue closed;
  setUp(() => NewVersionBar.store = closed = MemoryValue());

  Map<String, Object?> info(
          {bool available = true,
          String latest = '0.3.0',
          String? android = 'https://play.google.com/a',
          String? ios = 'https://apps.apple.com/a'}) =>
      {
        'GET /api/v1/app': {
          'updateAvailable': available,
          'latestVersion': latest,
          'androidStoreUrl': android,
          'iosStoreUrl': ios,
        }
      };

  Future<void> open(WidgetTester tester, Map<String, Object?> answers) async {
    final session = await sessionWith(answers, login: false);
    await show(tester, HomeShell(key: UniqueKey(), session: session));
  }

  List<String> stores(WidgetTester tester, {bool opens = true}) {
    final opened = <String>[];
    const channel = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'launch') {
        opened.add('${(call.arguments as Map)['url']}');
      }
      return opens;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    return opened;
  }

  testWidgets('새 버전이 있으면 보이고, 닫으면 다음 새 버전이 나올 때까지 보이지 않는다', (tester) async {
    await open(tester, info());
    expect(find.text(text), findsOneWidget);
    await tester.tap(find.byTooltip('새 버전 안내 닫기'));
    await tester.pumpAndSettle();
    expect(find.text(text), findsNothing);
    expect(closed.value, '0.3.0');

    await open(tester, info());
    expect(find.text(text), findsNothing);
    await open(tester, info(latest: '0.3.1'));
    expect(find.text(text), findsOneWidget);
  });

  testWidgets('화면을 튀지 않게 밀어 내리고, 닫으면 제자리로 올라간다', (tester) async {
    tester.view.padding =
        FakeViewPadding(top: 24 * tester.view.devicePixelRatio);
    addTearDown(tester.view.reset);
    double top() => tester.getRect(find.byTooltip('검색')).top;

    await open(tester, info(available: false));
    final before = top();
    final session = await sessionWith(info(), login: false);
    await tester.pumpWidget(
        MaterialApp(home: HomeShell(key: UniqueKey(), session: session)));
    final downs = <double>[];
    for (var i = 0; i < 30; i++) {
      await tester.pump(const Duration(milliseconds: 20));
      downs.add(top());
    }
    expect(downs.first, before);
    for (var i = 1; i < downs.length; i++) {
      expect(downs[i], inInclusiveRange(downs[i - 1], downs[i - 1] + 16));
    }
    expect(downs.last, before + 48);

    await tester.tap(find.byTooltip('새 버전 안내 닫기'));
    await tester.pump();
    expect(top(), before + 48);
    await tester.pumpAndSettle();
    expect(top(), before);
  });

  testWidgets('다른 탭에서는 보이지 않고, 홈으로 돌아오면 다시 보인다', (tester) async {
    await open(tester, info());
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.text(text), findsNothing);
    await tester.tap(find.byTooltip('홈'));
    await tester.pumpAndSettle();
    expect(find.text(text), findsOneWidget);
  });

  testWidgets('권하지 않거나, 이 폰의 스토어 주소가 없거나 https가 아니면 보이지 않는다', (tester) async {
    for (final answers in [
      info(available: false),
      info(android: null),
      info(android: 'http://play.google.com/a'),
    ]) {
      await open(tester, answers);
      expect(find.text(text), findsNothing);
      expect(find.byTooltip('검색'), findsOneWidget);
    }
  });

  testWidgets('업데이트를 누르면 이 폰의 스토어를 연다', (tester) async {
    final opened = stores(tester);
    await open(tester, info());
    await tester.tap(find.text('업데이트'));
    await tester.pumpAndSettle();
    expect(
        opened.single,
        defaultTargetPlatform == TargetPlatform.iOS
            ? 'https://apps.apple.com/a'
            : 'https://play.google.com/a');
    expect(find.text('스토어를 열지 못했습니다.'), findsNothing);
  },
      variant: const TargetPlatformVariant(
          {TargetPlatform.android, TargetPlatform.iOS}));

  testWidgets('스토어를 열지 못하면 알린다', (tester) async {
    stores(tester, opens: false);
    await open(tester, info());
    await tester.tap(find.text('업데이트'));
    await tester.pumpAndSettle();
    expect(find.text('스토어를 열지 못했습니다.'), findsOneWidget);
  });

  testWidgets('작은 폰의 큰 글자에서도 넘치지 않고, 누르는 곳과 글자 대비가 충분하다', (tester) async {
    final handle = tester.ensureSemantics();
    for (final scale in [1.0, 2.0]) {
      phone(tester, size: const Size(320, 640), textScale: scale);
      await open(tester, info());
      expect(find.text(text), findsOneWidget);
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
    }
    handle.dispose();
  });
}
