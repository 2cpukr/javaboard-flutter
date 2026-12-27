import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/photo/auth_image.dart';

import '../support/fake_server.dart';
import '../support/one_phone.dart';
import '../support/photos.dart';

/// 첫 화면의 배너가 늦게 와도 아래 글은 움직이지 않습니다.
void main() {
  Object banners({bool sized = true, int id = 3}) => {
        'banners': [
          {
            'id': id,
            'imageUrl': '/site-images/$id.png',
            if (sized) 'width': 40,
            if (sized) 'height': 20,
            'alt': '안내',
            'clickUrl': null,
          }
        ],
        'seenPath': '/go/seen',
      };

  http.Response? picture(http.Request req) =>
      req.url.path.startsWith('/site-images/')
          ? http.Response.bytes(pngPhoto, 200)
          : null;

  double firstPost(WidgetTester tester) =>
      tester.getTopLeft(find.textContaining('제목 1').first).dy;

  testWidgets('글이 처음 보일 때 이미 배너의 자리가 있고, 그림이 와도 글이 그대로다', (tester) async {
    final phone = OnePhone(tester);
    final asked = <String>[];
    await phone.open(FakeServer()..wait = (_) => Future.value(),
        banners: banners(), settle: false, answer: (req) {
      asked.add(req.url.path);
      return picture(req);
    });
    for (var i = 0; i < 20 && find.text('글 제목 1').evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 10));
    }
    expect(find.byType(AuthImage), findsOneWidget);
    final room = tester.getSize(find.byType(AuthImage));
    expect(room.width / room.height, closeTo(2, 0.02));
    final before = firstPost(tester);
    await tester.pumpAndSettle();
    expect(asked, contains('/site-images/3.png'));
    expect(firstPost(tester), before);
    expect(asked.where((path) => path == '/api/v1/banners'), hasLength(1));
  });

  testWidgets('앱을 다시 켜면 지난번 배너만큼 비워 두고, 이번 배너가 오기 전에는 그림도 받지 않는다',
      (tester) async {
    final phone = OnePhone(tester);
    await phone.open(FakeServer(), banners: banners(), answer: picture);
    await phone.close();

    final answer = Completer<void>();
    final asked = <String>[];
    await phone.open(FakeServer()..wait = (_) => answer.future,
        banners: banners(id: 4), settle: false, answer: (req) {
      if (req.method == 'POST' || req.url.path.startsWith('/site-images')) {
        asked.add('$req'.split(' ').last);
      }
      return picture(req);
    });
    expect(find.byType(AuthImage), findsNothing);
    expect(asked, isEmpty);
    final before = firstPost(tester);
    answer.complete();
    await tester.pumpAndSettle();
    expect(find.byType(AuthImage), findsOneWidget);
    expect(
        asked,
        unorderedEquals([
          'http://server/site-images/4.png',
          'http://server/go/seen?i=4-HOME_TOP',
        ]));
    expect(firstPost(tester), before);
  });

  testWidgets('지난번 배너가 없어졌거나 받지 못하면 빈자리를 남기지 않는다', (tester) async {
    final phone = OnePhone(tester);
    await phone.open(FakeServer());
    final none = firstPost(tester);
    await phone.open(FakeServer(), banners: banners(), answer: picture);
    expect(firstPost(tester), greaterThan(none + 100));

    await phone.open(FakeServer(), answer: (_) {
      throw http.ClientException('no network');
    });
    expect(firstPost(tester), none);
  });

  testWidgets('크기를 주지 않는 옛 서버에서도 배너가 보인다', (tester) async {
    final phone = OnePhone(tester);
    await phone.open(FakeServer(),
        banners: banners(sized: false), answer: picture);
    expect(find.byType(AuthImage), findsOneWidget);
    await phone.open(FakeServer(),
        banners: banners(sized: false), answer: picture);
    expect(find.byType(AuthImage), findsOneWidget);
  });
}
