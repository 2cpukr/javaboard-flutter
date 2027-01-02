import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/message/message_write_screen.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

/// 쓰기 제한: 다 쓴 뒤가 아니라 쓰기 전에 까닭과 언제부터인지 알립니다.
void main() {
  Map<String, Object?> wait(int millis) => {
        'reason': '10분에 1개까지 쓸 수 있습니다.',
        'then': '16:45부터 다시 쓸 수 있습니다.',
        'millis': millis,
      };
  final told = find.textContaining('10분에 1개까지 쓸 수 있습니다.\n16:45부터');
  final box = find.byType(TextField);

  Future<Session> article(WidgetTester tester, Object? commentWait) async {
    phone(tester);
    final server = FakeServer();
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': (http.Request req) async {
        final answer = await server.handle(req);
        return withValue(answer, 'commentWait', commentWait);
      },
      'GET /api/v1/boards/free/post-wait': wait(600000),
    }, server: server);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    return session;
  }

  testWidgets('글쓰기를 누르면 알리고 쓰는 화면을 열지 않는다', (tester) async {
    phone(tester);
    Object? answer = wait(600000);
    final session = await sessionWith({
      'GET /api/v1/boards/free/post-wait': (_) =>
          answer ?? http.Response('', 204),
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    await tester.tap(find.byTooltip('글쓰기'));
    await tester.pumpAndSettle();
    expect(told, findsOneWidget);
    expect(find.byType(ArticleWriteScreen), findsNothing);

    answer = null;
    await tester.tap(find.byTooltip('글쓰기'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleWriteScreen), findsOneWidget);
  });

  testWidgets('글에 무엇이 나가는지는 제목 옆 물음표로 보인다', (tester) async {
    phone(tester);
    const cost = '토큰 1,000개를 씁니다. 남은 토큰 3,000개';
    Object? answer = {'note': cost};
    final session = await sessionWith({
      'GET /api/v1/boards/free/post-wait': (_) => http.Response('', 204),
      'GET /api/v1/boards/free/post-cost': (_) =>
          answer ?? http.Response('', 204)
    });
    Future<void> write() async {
      await show(
          tester,
          ArticleListScreen(
              key: UniqueKey(),
              session: session,
              board: const BoardItem('free', '자유게시판')));
      await tester.tap(find.byTooltip('글쓰기'));
      await tester.pumpAndSettle();
      expect(find.byType(ArticleWriteScreen), findsOneWidget);
    }

    final mark = find.byTooltip('글쓰기 설명');
    await write();
    expect(find.text(cost), findsNothing);
    await tester.tap(mark);
    await tester.pumpAndSettle();
    expect(find.text(cost), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    answer = null;
    await write();
    expect(mark, findsNothing);
  });

  testWidgets('댓글 칸은 닫혀 있다가 시간이 되면 열린다', (tester) async {
    await article(tester, wait(600000));
    expect(told, findsOneWidget);
    expect(box, findsNothing);
    await tester.tap(wordBox('댓글').first);
    await tester.pumpAndSettle();
    expect(told, findsNWidgets(2));
    expect(box, findsNothing);
    await tester.pumpWidget(const SizedBox());

    await article(tester, wait(1500));
    expect(find.textContaining('초 뒤에 다시 쓸 수 있습니다.'), findsOneWidget);
    await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 1600)));
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(box, findsOneWidget);
  });

  testWidgets('제한이 없으면 댓글 칸이 그대로 보인다', (tester) async {
    await article(tester, null);
    expect(box, findsOneWidget);
  });

  testWidgets('한줄 게시판은 입력 칸 대신 알린다', (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'board': {'name': '한줄', 'listScope': 'ALL'},
        'skin': 'oneline',
        'permissions': {'write': true},
        'postForm': false,
      },
      'GET /api/v1/boards/free/post-wait': wait(600000),
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '한줄')));
    expect(told, findsOneWidget);
    expect(find.byTooltip('쓰기'), findsNothing);
  });

  testWidgets('지금 보낼 수 없으면 쪽지 쓰는 칸 대신 까닭을 보인다', (tester) async {
    phone(tester);
    const why = '가입 후 1일이 지나야 쪽지를 쓸 수 있습니다.';
    final session = await sessionWith({
      'GET /api/v1/messages/compose': http.Response.bytes(
          json({'detail': why}).bodyBytes, 429,
          headers: {'content-type': 'application/json; charset=utf-8'}),
    });
    await show(tester, MessageWriteScreen(session: session));
    expect(find.text(why), findsOneWidget);
    expect(box, findsNothing);
    expect(find.text('보내기'), findsNothing);
  });
}

/// [answer]의 JSON에 [key]를 [value]로 넣은 답.
http.Response withValue(http.Response answer, String key, Object? value) =>
    json({
      ...jsonDecode(utf8.decode(answer.bodyBytes)) as Map<String, dynamic>,
      key: value
    });
