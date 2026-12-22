import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/screens/message_screen.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';
import 'package:javaboard_app/screens/messages_screen.dart';

import '../support/fake_server.dart';

/// 쪽지함의 검색과 여러 통 고르기, 쓰기의 최근 상대와 이전 내용 넣기, 사이트가 보낸 소식.
void main() {
  Map<String, Object?> box({String notice = '쪽지는 2년이 지나면 지워집니다.'}) => {
        'rows': [
          for (final id in [7, 8])
            {
              'id': id,
              'counterpart': '철수',
              'title': '쪽지 $id',
              'sentAt': '12-20',
              'readAt': '12-21 09:00',
              'received': false,
            }
        ],
        'page': 1,
        'totalPages': 1,
        'total': 2,
        'unread': 3,
        'notice': notice,
      };

  Future<List<List<String>>> openBox(WidgetTester tester) async {
    final asked = <String>[], sent = <String>[];
    phone(tester);
    await show(
        tester,
        MessagesScreen(
            session: await sessionWith({
          'GET /api/v1/messages': box(),
          'POST /api/v1/messages/keep': {'count': 1},
          'POST /api/v1/messages/delete': {'count': 2},
        }, asked: asked, sent: sent)));
    return [asked, sent];
  }

  testWidgets('쪽지함: 안 읽은 수, 안내, 읽은 시각을 보이고 닉네임으로 찾는다', (tester) async {
    final [asked, _] = await openBox(tester);
    expect(find.text('3'), findsOneWidget);
    expect(find.text('쪽지는 2년이 지나면 지워집니다.'), findsOneWidget);
    expect(find.textContaining('읽음 12-21 09:00'), findsNWidgets(2));

    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('제목+내용'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('닉네임').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '철수');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(
        asked.last,
        '/api/v1/messages?box=inbox&page=1&field=NICKNAME'
        '&q=${Uri.encodeQueryComponent('철수')}');
    expect(find.text('검색 결과 2통'), findsOneWidget);

    await tester.tap(find.byTooltip('검색 닫기'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/messages?box=inbox&page=1');
  });

  testWidgets('쪽지함: 여러 통을 골라 보관하고, 모두 골라 지운다', (tester) async {
    final [_, sent] = await openBox(tester);
    await tester.longPress(find.text('쪽지 7'));
    await tester.pumpAndSettle();
    expect(find.text('1통 선택'), findsOneWidget);
    await tester.tap(find.text('보관'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/messages/keep {"ids":[7],"keep":true}']);
    expect(find.byType(Checkbox), findsNothing);

    await tester.tap(find.byTooltip('여러 개 고르기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('모두'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.last, 'POST /api/v1/messages/delete {"ids":[7,8]}');
  });

  testWidgets('보관함에서는 고른 쪽지의 보관을 푼다. 탭을 옮기면 고르기가 끝난다', (tester) async {
    final [_, sent] = await openBox(tester);
    await tester.longPress(find.text('쪽지 7'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보관함'));
    await tester.pumpAndSettle();
    expect(find.byType(Checkbox), findsNothing);
    await tester.longPress(find.text('쪽지 8'));
    await tester.pumpAndSettle();
    expect(find.text('삭제'), findsNothing);
    await tester.tap(find.text('보관 해제'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/messages/keep {"ids":[8],"keep":false}']);
  });

  testWidgets('쪽지 쓰기: 최근 상대를 눌러 넣고, 받을 수 없는 닉네임은 보내지 않는다', (tester) async {
    final sent = <String>[];
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            session: await sessionWith({
          'GET /api/v1/messages/compose': {
            'recipients': [],
            'recent': ['철수', '영희'],
            'maxRecipients': 1,
          },
          'GET /api/v1/messages/recipients/check': {
            'nickname': '없는이',
            'available': false
          },
          'POST /api/v1/messages': {'sent': 1},
        }, sent: sent)));
    expect(find.text('이전 내용 넣기'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, '철수'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(InputChip, '철수'), findsOneWidget);
    expect(find.widgetWithText(ActionChip, '철수'), findsNothing);
    await tester.tap(find.widgetWithText(ActionChip, '영희'));
    await tester.pumpAndSettle();
    expect(find.text('받는 사람은 한 번에 1명까지 지정할 수 있습니다.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).at(0), '없는이');
    await tester.enterText(find.byType(TextField).at(1), '제목');
    await tester.enterText(find.byType(TextField).at(2), '내용');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(find.text('없는이: 쪽지를 받을 수 없는 회원입니다.'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField).at(0), '');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('"recipients":["철수"]'));
  });

  testWidgets('답장: 이전 내용을 내 글 아래에 넣고 뺀다', (tester) async {
    const quote = '\n\n----- 이전 쪽지 -----\n보낸 사람: 철수\n\n안녕하세요';
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            replyTo: 7,
            session: await sessionWith({
              'GET /api/v1/messages/compose': {
                'recipients': ['철수'],
                'title': 'Re: 안녕',
                'quote': quote,
              },
            })));
    String body() =>
        tester.widget<TextField>(find.byType(TextField).last).controller!.text;
    await tester.enterText(find.byType(TextField).last, '네');
    await tester.tap(find.text('이전 내용 넣기'));
    await tester.pumpAndSettle();
    expect(body(), '네$quote');
    await tester.tap(find.text('이전 내용 빼기'));
    await tester.pumpAndSettle();
    expect(body(), '네');
  });

  testWidgets('사이트가 보낸 소식: 웹에서 보기 버튼과 답장할 수 없다는 안내', (tester) async {
    for (final (notice, label) in [
      (false, '웹에서 보기 · 수신거부'),
      (true, '웹에서 보기'),
    ]) {
      await show(
          tester,
          MessageScreen(
              key: UniqueKey(),
              id: 7,
              session: await sessionWith({
                'GET /api/v1/messages/7': {
                  'id': 7,
                  'box': 'inbox',
                  'counterpart': '사이트',
                  'title': '소식',
                  'content': '내용',
                  'fromSite': true,
                  'mailingUrl': '/marketing/1/x',
                  'notice': notice,
                }
              })));
      expect(find.text(label), findsOneWidget);
      expect(find.text('사이트에서 보낸 쪽지라 답장할 수 없습니다.'), findsOneWidget);
      expect(find.text('답장'), findsNothing);
    }
  });
}
