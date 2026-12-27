import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/message_screen.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';
import 'package:javaboard_app/widgets/auth_image.dart';
import 'package:javaboard_app/widgets/chosen_file.dart';
import 'package:javaboard_app/widgets/message_tile.dart';

import '../support/fake_server.dart';
import '../support/photos.dart';

/// 쪽지에 붙인 사진: 고르기, 보내기, 보기.
void main() {
  Finder button(String label) => find.ancestor(
      of: find.byTooltip(label), matching: find.byType(IconButton));

  Future<List<String>> open(WidgetTester tester,
      {int max = 3, int picked = 1, Object? answer}) async {
    final sent = <String>[];
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            pickPhotos: ({required camera}) async => [
                  for (var i = 1; i <= picked; i++)
                    UploadFile(camera ? '찍은$i.jpg' : '앨범$i.jpg', jpegPhoto)
                ],
            session: await sessionWith({
              'GET /api/v1/messages/compose': {
                'recipients': ['철수'],
                'maxRecipients': 10,
                'notice': '안내 글',
                'photoMax': max,
                'photoMaxBytes': 10 * 1024 * 1024,
              },
              'POST /api/v1/messages': answer ?? {'sent': 1},
            }, sent: sent)));
    return sent;
  }

  Future<void> write(WidgetTester tester) async {
    await tester.enterText(find.byType(TextField).at(1), '제목');
    await tester.enterText(find.byType(TextField).at(2), '내용');
  }

  testWidgets('사진 단추는 제자리에 있고 고른 사진은 아래에 붙으며, 다 차면 단추가 흐려진다', (tester) async {
    await open(tester, picked: 2);
    final place = tester.getRect(button('사진'));
    await tester.tap(button('사진'));
    await tester.pumpAndSettle();
    expect(find.byType(ChosenFile), findsNWidgets(2));
    expect(tester.getRect(button('사진')), place);

    // 한 장 자리에 두 장을 찍어 오면 앞의 것만 붙고 까닭을 알립니다.
    await tester.tap(button('사진 찍기'));
    await tester.pumpAndSettle();
    expect(find.byType(ChosenFile), findsNWidgets(3));
    expect(find.text('사진은 3장까지 붙일 수 있습니다.'), findsOneWidget);
    expect(tester.getRect(button('사진')).left, place.left);
    expect(tester.widget<IconButton>(button('사진')).onPressed, isNull);

    await tester.tap(find.byTooltip('첨부 빼기').first);
    await tester.pumpAndSettle();
    expect(find.byType(ChosenFile), findsNWidgets(2));
    expect(tester.widget<IconButton>(button('사진')).onPressed, isNotNull);
  });

  testWidgets('내용 아래에 버튼 한 줄, 고른 사진, 안내 글 순서로 있다', (tester) async {
    await open(tester);
    await tester.tap(button('사진'));
    await tester.pumpAndSettle();
    Rect at(Finder finder) => tester.getRect(finder);
    final send = at(find.widgetWithText(FilledButton, '보내기'));
    final cancel = at(find.widgetWithText(OutlinedButton, '취소'));
    expect(send.top, greaterThan(at(find.byType(TextField).at(2)).bottom));
    expect(cancel.center.dy, send.center.dy);
    expect(at(button('사진')).center.dy, send.center.dy);
    expect(at(button('사진 찍기')).right, lessThan(cancel.left));
    expect(at(find.byType(ChosenFile)).top, greaterThanOrEqualTo(send.bottom));
    expect(at(find.text('안내 글')).top,
        greaterThanOrEqualTo(at(find.byType(ChosenFile)).bottom));
  });

  testWidgets('사진과 함께 보내면 쪽지와 사진이 한 요청으로 간다', (tester) async {
    final sent = await open(tester);
    await write(tester);
    await tester.tap(button('사진'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(sent.single, startsWith('POST /api/v1/messages'));
    expect(sent.single, contains('name="message"'));
    expect(sent.single, contains('name="files"; filename='));
  });

  testWidgets('거절되면 까닭이 보이고 고른 사진은 그대로 있다', (tester) async {
    await open(tester,
        answer: json({'detail': '하루에 올릴 수 있는 파일 수를 넘었습니다.'}, 429));
    await write(tester);
    await tester.tap(button('사진'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(find.text('하루에 올릴 수 있는 파일 수를 넘었습니다.'), findsOneWidget);
    expect(find.byType(ChosenFile), findsOneWidget);
  });

  testWidgets('사진을 받지 않는 사이트(옛 서버 포함)에서는 단추가 없다', (tester) async {
    await open(tester, max: 0);
    expect(button('사진'), findsNothing);
  });

  testWidgets('받은 쪽지의 사진은 내용 아래에 보이고, 누르면 화면 가득 열린다', (tester) async {
    phone(tester);
    await show(
        tester,
        MessageScreen(
            id: 1,
            session: await sessionWith({
              'GET /api/v1/messages/1': {
                'id': 1,
                'box': 'inbox',
                'counterpart': '철수',
                'title': '사진 쪽지',
                'content': '사진 보냅니다',
                'sentAt': '2026-12-25 21:00:00',
                'photos': [
                  {
                    'id': 7,
                    'name': '앞면.jpg',
                    'size': '2MB',
                    'url': '/api/v1/messages/1/photos/7'
                  }
                ],
              },
              'GET /api/v1/messages/1/photos/7': (http.Request _) =>
                  http.Response.bytes(jpegPhoto, 200),
            })));
    await tester.pumpAndSettle();
    expect(find.byType(TapPhoto), findsOneWidget);
    // 사진은 시험 시계 밖에서 풀립니다.
    await tester.runAsync(() async {
      while (tester.getSize(find.byType(TapPhoto)).height < 100) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        await tester.pump();
      }
    });
    await tester.tap(find.byType(TapPhoto));
    await tester.pumpAndSettle();
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  testWidgets('목록에서 사진이 붙은 쪽지에는 클립이 있다', (tester) async {
    Widget tile(bool photos) => MessageTile({
          'title': '제목',
          'counterpart': '철수',
          'received': true,
          'photos': photos
        }, inKept: false, onTap: () {}, onLongPress: () {});
    await show(
        tester, Scaffold(body: Column(children: [tile(true), tile(false)])));
    expect(find.byIcon(Icons.attach_file), findsOneWidget);
  });
}
