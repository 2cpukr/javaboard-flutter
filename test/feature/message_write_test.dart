import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/message/message_write_screen.dart';
import 'package:javaboard_app/widgets/error_bar.dart';

import '../support/fake_server.dart';

/// 새 쪽지의 받는 사람 칸: 이름표, 최근 주고받은 회원, 적은 닉네임을 언제 확인하는지.
void main() {
  final to = find.byType(TextField).at(0);
  final title = find.byType(TextField).at(1);
  final content = find.byType(TextField).at(2);
  Finder tag(String name) => find.descendant(
      of: find.byType(InputDecorator).first,
      matching: find.widgetWithText(InputChip, name));
  Finder recent(String name) => find.widgetWithText(ActionChip, name);

  /// 새 쪽지를 엽니다. 쪽지를 받을 수 있는 회원은 철수와 영희뿐입니다.
  Future<(List<String>, List<String>)> open(WidgetTester tester,
      {String? toKey, String? title}) async {
    final asked = <String>[], sent = <String>[];
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            toKey: toKey,
            title: title,
            session: await sessionWith({
              'GET /api/v1/messages/compose': {
                'recipients': [if (toKey != null) '철수'],
                'recent': ['철수', '영희'],
                'maxRecipients': 10,
              },
              'GET /api/v1/messages/recipients/check': (http.Request req) {
                final name = req.url.queryParameters['nickname'];
                return {
                  'nickname': name,
                  'available': ['철수', '영희'].contains(name)
                };
              },
              'POST /api/v1/messages': {'sent': 1},
            }, asked: asked, sent: sent)));
    asked.clear();
    return (asked, sent);
  }

  testWidgets('이름을 눌러 왔으면 그 회원이 칸 안에 있고, 최근 회원은 보이지 않는다', (tester) async {
    await open(tester, toKey: 'key1');
    expect(tag('철수'), findsOneWidget);
    expect(find.text('최근 주고받은 회원'), findsNothing);

    // 그래도 더 적어 여럿에게 보낼 수 있습니다.
    await tester.enterText(to, '영희');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(tag('철수'), findsOneWidget);
    expect(tag('영희'), findsOneWidget);
  });

  testWidgets('장터 글에서 왔으면 글 제목이 제목 칸에 있고, 그대로 닫을 때는 묻지 않는다', (tester) async {
    final (_, sent) = await open(tester, toKey: 'key1', title: '서버 팝니다');
    expect(tester.widget<TextField>(title).controller!.text, '서버 팝니다');
    await tester.enterText(content, '아직 있나요');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(sent.single, contains('"title":"서버 팝니다"'));
  });

  testWidgets('닉네임을 적다가 최근 회원을 고르면, 적던 글자는 지워지고 그대로 보내진다', (tester) async {
    final (_, sent) = await open(tester);
    await tester.enterText(to, '철');
    await tester.tap(recent('철수'));
    await tester.pumpAndSettle();
    expect(tag('철수'), findsOneWidget);
    expect(recent('철수'), findsNothing);
    expect(tester.widget<TextField>(to).controller!.text, isEmpty);

    await tester.enterText(title, '제목');
    await tester.enterText(content, '내용');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(find.byType(ErrorBar), findsNothing);
    expect(sent.single, contains('"recipients":["철수"]'));
  });

  testWidgets('이름표를 빼면 최근 회원에 다시 나온다', (tester) async {
    await open(tester);
    await tester.tap(recent('철수'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('철수 빼기'));
    await tester.pumpAndSettle();
    expect(tag('철수'), findsNothing);
    expect(recent('철수'), findsOneWidget);
  });

  testWidgets('없는 닉네임은 다음 칸으로 가면 바로 알리고, 고쳐 적으면 그 말이 사라진다', (tester) async {
    final (_, sent) = await open(tester);
    final error = find.widgetWithText(ErrorBar, '없는이: 쪽지를 받을 수 없는 회원입니다.');
    await tester.enterText(to, '없는이');
    await tester.pumpAndSettle();
    expect(error, findsNothing);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    expect(tester.widget<TextField>(to).controller!.text, '없는이');

    await tester.enterText(to, '영희');
    await tester.pump();
    expect(error, findsNothing);
    await tester.tap(title);
    await tester.pumpAndSettle();
    expect(tag('영희'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('닉네임을 확인하는 동안 다른 칸으로 가면, 답이 와도 그 칸에 그대로 있다', (tester) async {
    phone(tester);
    final server = FakeServer();
    final session = await server.session();
    await show(tester, MessageWriteScreen(session: session));
    final slow = Completer<void>();
    server.wait = (_) => slow.future;
    await tester.enterText(to, '산들바람');
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pump();
    await tester.enterText(content, '내용');
    slow.complete();
    await tester.pumpAndSettle();
    expect(tag('산들바람'), findsOneWidget);
    expect(tester.widget<TextField>(content).focusNode!.hasFocus, isTrue);
  });

  testWidgets('제목에서 자판의 다음 키를 누르면 "이전 내용 가져오기"를 지나 내용으로 간다', (tester) async {
    phone(tester);
    await show(
        tester,
        MessageWriteScreen(
            session: await FakeServer().session(), to: '철수', replyTo: 7));
    expect(find.text('이전 내용 가져오기'), findsOneWidget);
    // 답장에는 받는 사람 칸이 없어 제목이 첫 칸입니다.
    await tester.tap(find.byType(TextField).first);
    await tester.testTextInput.receiveAction(TextInputAction.next);
    await tester.pumpAndSettle();
    expect(
        tester
            .widget<TextField>(find.byType(TextField).last)
            .focusNode!
            .hasFocus,
        isTrue);
  });
}
