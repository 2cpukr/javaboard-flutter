import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/request_key.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/message_write_screen.dart';

import '../support/fake_server.dart';

/// 답을 못 받고 다시 보낸 글·쪽지·포인트가 두 번 되지 않게 같은 값을 붙여 보냅니다.
void main() {
  final keys = <String?>[];
  late List<http.Response Function()> answers;

  ApiClient api({TokenStore? tokens}) => ApiClient(
      baseUrl: 'http://server',
      tokens: tokens,
      client: MockClient((req) async {
        if (req.url.path == '/api/v1/auth/refresh') {
          return json({'accessToken': 'new', 'refreshToken': 'r2'});
        }
        keys.add(req.headers['Idempotency-Key']);
        return answers.removeAt(0)();
      }));

  setUp(keys.clear);

  http.Response lost() => throw http.ClientException('연결 끊김');

  test('답을 못 받으면 같은 값, 답을 받은 뒤나 내용을 바꾸면 새 값', () async {
    final client = api();
    final once = RequestKey();
    answers = [
      lost,
      () => json({'id': 1}, 201),
      () => json({'id': 2}, 201)
    ];
    await expectLater(client.postOnce(once, '/a', {'t': 1}), throwsException);
    await client.postOnce(once, '/a', {'t': 1});
    await client.postOnce(once, '/a', {'t': 1});
    expect(keys[0], matches(RegExp(r'^[0-9a-f]{32}$')));
    expect(keys[1], keys[0]);
    expect(keys[2], isNot(keys[0]), reason: '이미 올린 뒤에 또 올리는 것은 새 요청');

    keys.clear();
    answers = [
      lost,
      lost,
      () => json({'id': 3}, 201)
    ];
    await expectLater(client.postOnce(once, '/a', {'t': 1}), throwsException);
    await expectLater(client.postOnce(once, '/a', {'t': 2}), throwsException);
    await client.postOnce(once, '/b', {'t': 2});
    expect(keys.toSet(), hasLength(3));
  });

  test('사진과 함께 보낼 때도 같은 값, 토큰을 새로 받아 다시 보낼 때도 같은 값', () async {
    final tokens = MemoryTokenStore();
    await tokens.save({'accessToken': 'old', 'refreshToken': 'r'});
    final client = api(tokens: tokens);
    final once = RequestKey();
    const photo = UploadFile('a.png', [1, 2, 3]);
    Future<dynamic> send(UploadFile file) =>
        client.sendWithFiles('POST', '/a', 'article', {'title': 't'}, [file],
            once: once);
    answers = [
      () => json({'detail': '로그인이 필요합니다.'}, 401),
      lost,
      () => json({'id': 1}, 201),
    ];
    await expectLater(send(photo), throwsException);
    await send(photo);
    expect(keys, hasLength(3));
    expect(keys.toSet(), hasLength(1));
    expect(keys.first, isNotNull);

    keys.clear();
    answers = [
      lost,
      () => json({'id': 2}, 201)
    ];
    await expectLater(send(photo), throwsException);
    await send(const UploadFile('b.png', [1, 2, 3]));
    expect(keys[1], isNot(keys[0]), reason: '다른 사진');
  });

  test('두 번 돼도 되는 요청에는 붙이지 않음', () async {
    answers = [() => json({}), () => json({})];
    final client = api();
    await client.post('/a', {'t': 1});
    await client
        .sendWithFiles('PUT', '/a', 'article', {}, [const UploadFile('a', [])]);
    expect(keys, [null, null]);
  });

  testWidgets('닉네임을 확인하는 동안 보내기를 눌러도, 한 사람에게 한 번만 보낸다', (tester) async {
    final slow = Completer<void>();
    final sent = <String>[];
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          if (req.method == 'POST') {
            sent.add(req.body);
            return json({'sent': 1}, 201);
          }
          if (req.url.path.endsWith('/check')) await slow.future;
          return json({'nickname': '이웃', 'available': true});
        })));
    await show(tester, MessageWriteScreen(session: session));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '이웃');
    // 칸을 떠나면서 한 번, 보내면서 또 한 번 확인합니다.
    await tester.enterText(fields.at(1), '제목');
    await tester.enterText(fields.at(2), '내용');
    await tester.tap(find.text('보내기'));
    await tester.pump();
    slow.complete();
    await tester.pumpAndSettle();
    expect(sent, ['{"recipients":["이웃"],"title":"제목","content":"내용"}']);
  });

  testWidgets('쪽지 화면에서 보내기를 다시 눌러도 같은 값', (tester) async {
    final sent = <String?>[];
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          if (req.method != 'POST') {
            return json({'nickname': '이웃', 'available': true});
          }
          sent.add(req.headers['Idempotency-Key']);
          return sent.length == 1
              ? http.Response(jsonEncode({}), 502)
              : json({'sent': 1}, 201);
        })));
    await tester
        .pumpWidget(MaterialApp(home: MessageWriteScreen(session: session)));
    await tester.pumpAndSettle();
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), '이웃');
    await tester.enterText(fields.at(1), '제목');
    await tester.enterText(fields.at(2), '내용');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    expect(sent[0], isNotNull);
    expect(sent[1], sent[0]);
  });
}
