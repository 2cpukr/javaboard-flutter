import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/models.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/account_screen.dart';
import 'package:javaboard_app/widgets/attachment_list.dart';

import '../support/fake_server.dart';

/// 비밀번호 없는(SNS 가입) 계정의 본인 확인과, 회원만 받는 첨부 파일.
void main() {
  /// 카카오만 연동된, 비밀번호 없는 회원의 계정 정보 화면. 바꾸는 요청을 돌려줍니다.
  Future<List<String>> open(WidgetTester tester,
      {http.Response Function()? save}) async {
    final sent = <String>[];
    final profile = {
      'profile': {
        'username': 'kakao_1',
        'nickname': '나',
        'email': 'me@a.com',
        'hasPassword': false,
      },
      'social': [
        {
          'provider': 'naver',
          'label': '네이버',
          'linked': false,
          'available': true
        },
        {'provider': 'kakao', 'label': '카카오', 'linked': true}
      ],
    };
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: MemoryTokenStore(),
        client: MockClient((req) async {
          final path = req.url.path;
          if (path == '/api/v1/auth/login') {
            return json({
              'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
              'member': {'nickname': '나'}
            });
          }
          if (req.method == 'GET') {
            return switch (path) {
              '/api/v1/me/profile' => json(profile),
              '/api/v1/me/reauth' =>
                json({'required': true, 'providers': [], 'email': true}),
              _ => json({}, 404),
            };
          }
          if (path == '/api/v1/me/reauth/email/confirm') {
            return json({'reauthTicket': 'ticket'});
          }
          if (path == '/api/v1/me/reauth/email') return json(null, 202);
          sent.add('${req.method} $path ${req.body}');
          if (path == '/api/v1/me/profile') {
            return save?.call() ?? json({'profile': profile});
          }
          return json(null, 204);
        })));
    await session.login('me', 'pw');
    phone(tester, size: const Size(600, 2400));
    await show(tester, AccountScreen(session: session));
    return sent;
  }

  /// 이메일 코드로 본인 확인을 마칩니다.
  Future<void> check(WidgetTester tester) async {
    await tester.tap(find.text('이메일로 확인 코드 보내기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'ABCD1234');
    await tester.tap(find.text('확인'));
    await tester.pumpAndSettle();
  }

  final save = find.widgetWithText(FilledButton, '저장');

  testWidgets('닉네임만 바꾸면 묻지 않고, 이메일을 바꾸면 본인 확인을 거친다', (tester) async {
    final sent = await open(tester);
    await tester.enterText(find.byType(TextField).at(0), '새이름');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(sent.single, isNot(contains('reauthTicket')));

    await tester.enterText(find.byType(TextField).at(1), 'new@a.com');
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(sent, hasLength(1), reason: '본인 확인 전에는 보내지 않음');
    expect(tester.widget<FilledButton>(save).onPressed, isNull);
    await check(tester);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(sent.last, contains('"email":"new@a.com"'));
    expect(sent.last, contains('"reauthTicket":"ticket"'));
  });

  testWidgets('비밀번호 정하기: 칸이 틀리면 다시 확인하지 않고, 오래됐으면 다시 확인한다', (tester) async {
    var answer = json({
      'errors': {
        'newPassword': ['비밀번호는 8자 이상이어야 합니다.']
      }
    }, 400);
    final sent = await open(tester, save: () => answer);
    await tester.enterText(find.byType(TextField).at(2), 'short');
    await tester.enterText(find.byType(TextField).at(3), 'short');
    await tester.tap(save);
    await tester.pumpAndSettle();
    await check(tester);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('비밀번호는 8자 이상이어야 합니다.'), findsOneWidget);

    answer = json({'detail': '본인 확인이 필요합니다.'}, 400);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(sent, hasLength(2));
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('이메일로 확인 코드 보내기'), findsOneWidget);
  });

  testWidgets('SNS 연동 풀기와 탈퇴는 본인 확인을 마쳐야 보낸다', (tester) async {
    final sent = await open(tester);
    await tester.tap(find.text('연동 풀기'));
    await tester.pumpAndSettle();
    await check(tester);
    await tester.tap(find.widgetWithText(FilledButton, '연동 풀기'));
    await tester.pumpAndSettle();
    expect(sent.single,
        'DELETE /api/v1/me/social/kakao {"reauthTicket":"ticket"}');

    await tester.tap(find.text('회원 탈퇴'));
    await tester.pumpAndSettle();
    expect(find.textContaining('되돌릴 수 없습니다'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(sent, hasLength(1), reason: '그만두면 보내지 않음');
    await tester.tap(find.text('회원 탈퇴'));
    await tester.pumpAndSettle();
    await check(tester);
    await tester.tap(find.widgetWithText(FilledButton, '탈퇴하기'));
    await tester.pumpAndSettle();
    expect(sent.last, 'DELETE /api/v1/me {"reauthTicket":"ticket"}');
  });

  testWidgets('첨부 파일은 로그인 토큰과 함께 받아 저장하고, 거절되면 서버의 이유를 보인다', (tester) async {
    final asked = <String?>[];
    var answer = http.Response.bytes([1, 2, 3], 200);
    final api = ApiClient(
        baseUrl: 'http://server',
        tokens: MemoryTokenStore(),
        client: MockClient((req) async {
          asked.add(req.headers['Authorization']);
          return answer;
        }));
    await api.tokens.save({'accessToken': 'a', 'refreshToken': 'r'});
    final saved = <(String, Uint8List)>[];
    await show(
        tester,
        Scaffold(
            body: AttachmentList(
          api: api,
          canDownload: true,
          files: const [
            Attachment(
                id: 3, name: '드라이버.zip', size: '1MB', downloadUrl: '/f/3')
          ],
          save: (name, bytes) async {
            saved.add((name, bytes));
            return true;
          },
        )));
    await tester.tap(find.text('드라이버.zip'));
    await tester.pumpAndSettle();
    expect(asked, ['Bearer a']);
    expect(saved.single.$1, '드라이버.zip');
    expect(saved.single.$2, [1, 2, 3]);
    expect(find.text('파일을 저장했습니다.'), findsOneWidget);

    answer = json({'detail': '파일을 받을 권한이 없습니다.'}, 403);
    await tester.tap(find.text('드라이버.zip'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(saved, hasLength(1));
    expect(find.text('파일을 받을 권한이 없습니다.'), findsOneWidget);
  });
}
