import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/screens/message_screen.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';
import 'package:javaboard_app/screens/messages_screen.dart';
import 'package:javaboard_app/widgets/error_bar.dart';

import '../support/fake_server.dart';

/// 쪽지함의 줄, 검색, 여러 통 고르기, 읽기의 버튼, 쓰기의 최근 상대, 답장, 쓰던 쪽지 지키기, 사이트가 보낸 소식.
void main() {
  Map<String, Object?> box({String notice = '쪽지는 2년이 지나면 지워집니다.'}) => {
        'rows': [
          for (final id in [7, 8])
            {
              'id': id,
              'counterpart': '철수',
              'title': '쪽지 $id',
              'sentAt': '12-20',
              'readAt': '2026-12-21 09:00:27',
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

  /// 닉네임 [name]으로 찾습니다.
  Future<void> findByNickname(WidgetTester tester, String name) async {
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('제목+내용'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('닉네임').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), name);
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
  }

  testWidgets('쪽지함: 안 읽은 수와 목록 끝의 안내를 보이고, 닉네임으로 찾는다', (tester) async {
    final [asked, _] = await openBox(tester);
    const notice = '쪽지는 2년이 지나면 지워집니다.';
    expect(find.text('3'), findsOneWidget);
    expect(tester.getTopLeft(find.text(notice)).dy,
        greaterThan(tester.getBottomLeft(find.text('쪽지 8')).dy));

    await findByNickname(tester, '철수');
    expect(
        asked.last,
        '/api/v1/messages?box=inbox&page=1&field=NICKNAME'
        '&q=${Uri.encodeQueryComponent('철수')}');
    expect(find.text('검색 결과 2'), findsOneWidget);
    expect(find.text(notice), findsNothing);
    // 닉네임은 모두 같아야 찾으므로 칸에서부터 알립니다.
    expect(_field(tester, 0).decoration!.hintText, '닉네임 전체');

    await tester.tap(find.byTooltip('검색 닫기'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/messages?box=inbox&page=1');
  });

  testWidgets('쪽지함의 줄: 위는 제목, 아래는 상대와 시각. 안 읽은 것은 굵은 제목과 N', (tester) async {
    phone(tester);
    Map<String, Object?> row(String title, String name,
            {bool received = true, bool read = true}) =>
        {
          'id': title.hashCode,
          'title': title,
          'counterpart': name,
          'sentAt': '12-20',
          'readAt': read ? '2026-12-21 09:00:27' : null,
          'received': received,
        };
    final session = await sessionWith({
      'GET /api/v1/messages': {
        'rows': [
          row('새 쪽지', '철수', read: false),
          {...row('읽은 쪽지', '영희'), 'kept': true},
          {...row('소식', '자바보드'), 'fromSite': true},
          row('아직 안 읽음', '민수', received: false, read: false),
          row('상대가 읽음', '지우', received: false),
        ],
        'page': 1,
        'totalPages': 1,
      },
    });
    await show(tester, MessagesScreen(session: session));

    FontWeight weight(String title) =>
        tester.widget<Text>(find.text(title)).style!.fontWeight!;
    expect(weight('새 쪽지'), FontWeight.w600);
    expect(find.text('N'), findsOneWidget);
    expect(weight('읽은 쪽지'), FontWeight.normal);
    for (final meta in [
      '철수 · 12-20',
      '영희 · 12-20 · 보관',
      '[사이트] 자바보드 · 12-20',
      '민수 · 12-20 · 안 읽음',
      '지우 · 12-20',
    ]) {
      expect(find.text(meta), findsOneWidget);
    }
    expect(tester.getTopLeft(find.text('새 쪽지')).dy,
        lessThan(tester.getTopLeft(find.text('철수 · 12-20')).dy));

    // 보관함에는 받은 것과 보낸 것이 섞여 있어 보낸 것을 알립니다.
    await tester.tap(find.text('보관함'));
    await tester.pumpAndSettle();
    expect(find.text('영희 · 12-20'), findsOneWidget);
    expect(find.text('민수 · 12-20 · 보냄 · 안 읽음'), findsOneWidget);
  });

  testWidgets('쪽지함: 비었을 때의 말은 쪽지함마다 다르고, 닉네임으로 찾은 것이 없으면 왜인지 알린다',
      (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/messages': {'rows': [], 'page': 1, 'totalPages': 1}
    });
    await show(tester, MessagesScreen(session: session));
    for (final (tab, text) in [
      ('받은 쪽지', '받은 쪽지가 없습니다.'),
      ('보낸 쪽지', '보낸 쪽지가 없습니다.'),
      ('보관함', '보관한 쪽지가 없습니다.'),
    ]) {
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text(text), findsOneWidget);
    }
    await findByNickname(tester, '철');
    expect(find.text('찾은 쪽지가 없습니다.\n닉네임은 빠짐없이 써야 찾습니다.'), findsOneWidget);
  });

  testWidgets('쪽지함: 여러 통을 골라 보관하고, 모두 골라 지운다', (tester) async {
    final [_, sent] = await openBox(tester);
    await tester.longPress(find.text('쪽지 7'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('고른 쪽지 1'), findsOneWidget);
    // 고르는 중에는 쓰기 버튼이 줄을 가리지 않습니다.
    expect(find.byTooltip('쪽지 쓰기'), findsNothing);
    await tester.tap(find.text('보관'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/messages/keep {"ids":[7],"keep":true}']);
    expect(find.byType(Checkbox), findsNothing);
    expect(find.byTooltip('쪽지 쓰기'), findsOneWidget);

    await tester.tap(find.byTooltip('여러 개 고르기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('모두'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('고른 쪽지 2'), findsOneWidget);
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.last, 'POST /api/v1/messages/delete {"ids":[7,8]}');
  });

  testWidgets('쪽지함: 골라 지우면 그 줄만 빠지고, 보던 자리에 그대로 있다', (tester) async {
    phone(tester);
    final rows = [
      for (var id = 1; id <= 50; id++)
        {
          'id': id,
          'counterpart': '철수',
          'title': '쪽지 $id',
          'sentAt': '12-20',
          'readAt': '2026-12-21 09:00:27',
          'received': true,
        }
    ];
    final session = await sessionWith({
      'GET /api/v1/messages': (http.Request req) {
        final page = int.parse(req.url.queryParameters['page']!);
        return {
          'rows': rows.skip((page - 1) * 20).take(20).toList(),
          'page': page,
          'totalPages': (rows.length / 20).ceil(),
        };
      },
      'POST /api/v1/messages/delete': (http.Request req) {
        final ids = jsonDecode(req.body)['ids'] as List;
        rows.removeWhere((row) => ids.contains(row['id']));
        return {'count': ids.length};
      },
    });
    await show(tester, MessagesScreen(session: session));
    await tester.scrollUntilVisible(find.text('쪽지 30'), 200,
        scrollable: find.descendant(
            of: find.byType(ListView), matching: find.byType(Scrollable)));
    await tester.pumpAndSettle();
    double top(int id) => tester.getTopLeft(find.text('쪽지 $id')).dy;
    final before = [top(32), top(33)];

    await tester.longPress(find.text('쪽지 33'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('쪽지 34'));
    await tester.pumpAndSettle();
    expect([top(32), top(33)], before, reason: '고르기를 시작해도 줄이 밀리지 않음');
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(find.text('쪽지 33'), findsNothing);
    expect(find.text('쪽지 34'), findsNothing);
    expect([top(32), top(35)], before);
    expect(find.text('쪽지 2통을 지웠습니다.'), findsOneWidget);
  });

  testWidgets('쪽지함: 뒤로 가기는 고르기를 먼저 끝내고, 그다음 찾기를 닫는다', (tester) async {
    final [asked, _] = await openBox(tester);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await findByNickname(tester, '철수');
    await tester.longPress(find.text('쪽지 7'));
    await tester.pumpAndSettle();
    await back();
    expect(find.byType(Checkbox), findsNothing);
    expect(find.text('검색 결과 2'), findsOneWidget);
    await back();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('검색 결과 2'), findsNothing);
    expect(asked.last, '/api/v1/messages?box=inbox&page=1');
  });

  testWidgets('쪽지함과 쪽지: 받지 못하면 이유를 알리고, "다시 시도"를 누르면 그 자리에서 받는다',
      (tester) async {
    phone(tester);
    for (final (path, open, title) in [
      ('messages', (s) => MessagesScreen(session: s), '글 제목 1'),
      ('messages/1', (s) => MessageScreen(session: s, id: 1), '글 제목'),
    ]) {
      final answers = <String, Object?>{
        'GET /api/v1/$path': json({'detail': '잠시 뒤에 다시 해 주세요.'}, 500)
      };
      await show(tester, open(await sessionWith(answers)));
      expect(find.text('잠시 뒤에 다시 해 주세요.'), findsOneWidget);
      answers.clear();
      await tester.tap(find.text('다시 시도'));
      await tester.pumpAndSettle();
      expect(find.text('다시 시도'), findsNothing);
      expect(find.text(title), findsOneWidget);
    }
  });

  testWidgets('쪽지 읽기: 아래 버튼으로 보관하고, 지우면 쪽지함으로 돌아간다', (tester) async {
    phone(tester);
    final sent = <String>[];
    await show(
        tester,
        MessagesScreen(
            session: await sessionWith({
          'GET /api/v1/messages': box(),
          'GET /api/v1/messages/7': {
            'id': 7,
            'box': 'inbox',
            'counterpart': '철수',
            'title': '안녕',
            'content': '내용',
            'sentAt': '2026-12-21 10:00:12',
            'canAnswer': true,
          },
          'POST /api/v1/messages/keep': {'count': 1},
          'DELETE /api/v1/messages/7': null,
        }, sent: sent)));
    await tester.tap(find.text('쪽지 7'));
    await tester.pumpAndSettle();
    // 웹과 같은 순서이고, 신고와 차단을 할 수 없는 쪽지에는 메뉴가 없습니다.
    final at = [
      for (final label in ['삭제', '보관', '답장'])
        tester.getCenter(find.text(label)).dx
    ];
    expect(at, [...at]..sort());
    expect(find.byTooltip('쪽지 메뉴'), findsNothing);

    await tester.tap(find.text('보관'));
    await tester.pumpAndSettle();
    expect(find.text('보관했습니다.'), findsOneWidget);
    await tester.tap(find.text('보관 해제'));
    await tester.pumpAndSettle();
    expect(find.text('보관을 해제했습니다.'), findsOneWidget);
    expect(sent, [
      for (final keep in [true, false])
        'POST /api/v1/messages/keep {"ids":[7],"keep":$keep}'
    ]);

    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.last, startsWith('DELETE /api/v1/messages/7'));
    expect(find.byType(MessageScreen), findsNothing);
    expect(find.text('쪽지를 지웠습니다.'), findsOneWidget);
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
    expect(find.text('이전 내용 가져오기'), findsNothing);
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

  testWidgets('쪽지 쓰기: 적은 닉네임은 자판의 다음 키로 들어가고, 이어서 제목을 쓴다', (tester) async {
    final check = {'nickname': '영희', 'available': false};
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            session: await sessionWith(
                {'GET /api/v1/messages/recipients/check': check})));
    Future<void> next() async {
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
    }

    // 넣을 수 없는 닉네임이면 그 칸에 남아 고칩니다.
    await tester.enterText(find.byType(TextField).at(0), '영희');
    await next();
    expect(find.widgetWithText(ErrorBar, '영희: 쪽지를 받을 수 없는 회원입니다.'),
        findsOneWidget);
    expect(_editing(tester, 0).focusNode.hasFocus, isTrue);

    check['available'] = true;
    await next();
    expect(find.widgetWithText(InputChip, '영희'), findsOneWidget);
    expect(_field(tester, 0).controller!.text, isEmpty);
    expect(_editing(tester, 1).focusNode.hasFocus, isTrue);
  });

  /// 철수가 보낸 쪽지를 열고 답장을 누릅니다. 쓰기 화면의 값은 [FakeServer]가 진짜 서버처럼 줍니다.
  Future<(List<String>, List<String>)> answer(WidgetTester tester,
      {String title = '안녕'}) async {
    final asked = <String>[], sent = <String>[];
    phone(tester);
    await show(
        tester,
        MessageScreen(
            id: 7,
            session: await sessionWith({
              'GET /api/v1/messages/7': {
                'id': 7,
                'box': 'inbox',
                'counterpart': '철수',
                'counterpartNickname': '철수',
                'title': title,
                'content': '내용',
                'sentAt': '2026-12-21 10:00:12',
                'canAnswer': true,
              },
              'POST /api/v1/messages': {'sent': 1},
            }, asked: asked, sent: sent)));
    expect(find.text('2026-12-21 10:00'), findsOneWidget);
    await tester.tap(find.text('답장'));
    await tester.pumpAndSettle();
    return (asked, sent);
  }

  testWidgets('답장: 보낸 회원이 받는 사람에 들어 있어 내용만 쓰면 간다', (tester) async {
    final (asked, sent) = await answer(tester);
    expect(
        asked.last,
        '/api/v1/messages/compose?to=${Uri.encodeQueryComponent('철수')}'
        '&reply=7');
    expect(find.textContaining('받는 사람', findRichText: true), findsOneWidget);
    expect(find.text('받는 사람  철수', findRichText: true), findsOneWidget);
    // 받는 사람 칸은 없습니다: 제목과 내용만 있습니다.
    expect(find.byType(TextField), findsNWidgets(2));

    // 빠진 칸만, 보내기 바로 아래에 알립니다.
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ErrorBar, '내용을 입력해 주세요.'), findsOneWidget);
    expect(sent, isEmpty);

    await tester.enterText(find.byType(TextField).last, '네');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(
        sent.single,
        'POST /api/v1/messages {"recipients":["철수"],'
        '"title":"Re: 글 제목","content":"네"}');
    // 보내면 묻지 않고 쪽지로 돌아갑니다.
    expect(find.byType(MessageWriteScreen), findsNothing);
  });

  testWidgets('답장: 이전 내용은 한 번만 가져오고, 커서는 내가 쓰던 자리에 남는다', (tester) async {
    await answer(tester);
    const quote = '\n\n----- 이전 쪽지 -----\n이전 내용';
    final button = find.widgetWithText(TextButton, '이전 내용 가져오기');
    await tester.enterText(find.byType(TextField).last, '네');
    await tester.tap(button);
    await tester.pumpAndSettle();
    final content = _field(tester, 1).controller!;
    expect(content.text, '네$quote');
    expect(content.selection, const TextSelection.collapsed(offset: 1));
    expect(tester.widget<TextButton>(button).enabled, isFalse);

    // 지우면 다시 가져올 수 있습니다.
    await tester.enterText(find.byType(TextField).last, '네');
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(button).enabled, isTrue);
  });

  testWidgets('쪽지 쓰기: 쓰던 것이 있을 때만 버릴지 묻고 나간다', (tester) async {
    await answer(tester);
    Future<void> back() async {
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
    }

    await tester.enterText(find.byType(TextField).last, '네');
    await tester.pumpAndSettle();
    await back();
    expect(find.text('쓰던 쪽지를 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();
    expect(find.text('네'), findsOneWidget);
    await back();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.byType(MessageWriteScreen), findsNothing);

    // 아무것도 쓰지 않았으면 묻지 않습니다(서버가 채운 답장 제목은 쓴 것이 아님).
    await tester.tap(find.text('답장'));
    await tester.pumpAndSettle();
    await back();
    expect(find.byType(MessageWriteScreen), findsNothing);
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

TextField _field(WidgetTester tester, int index) =>
    tester.widget<TextField>(find.byType(TextField).at(index));

EditableText _editing(WidgetTester tester, int index) =>
    tester.widget<EditableText>(find.byType(EditableText).at(index));
