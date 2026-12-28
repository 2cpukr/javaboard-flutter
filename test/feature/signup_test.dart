import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/auth/human_check.dart';
import 'package:javaboard_app/auth/register_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/consents_screen.dart';

import '../support/fake_server.dart';

/// 아이디로 하는 회원가입(SNS로 하는 것은 social_sign_in_test.dart)과 선택 동의.
void main() {
  Finder box(String title) => find.widgetWithText(TextField, title);
  Finder inBox(String title, String text) =>
      find.descendant(of: box(title), matching: find.text(text));
  final join = find.text('가입하기');

  /// 가입 화면을 폰 크기로 열고, "가입하기"로 보낸 것을 돌려줍니다. 서버는 [answer]라고 답합니다.
  Future<List<Map>> open(WidgetTester tester,
      {Object? answer,
      bool reveal = true,
      HumanCheckWeb? humanCheck,
      List<String?>? tickets}) async {
    phone(tester);
    final sent = <Map>[];
    final session = await sessionWith({
      'GET /api/v1/app': {'passwordReveal': reveal},
      'POST /api/v1/auth/register': (http.Request req) {
        sent.add(jsonDecode(req.body) as Map);
        final ticket = req.headers['X-Human-Ticket'];
        tickets?.add(ticket);
        if (humanCheck != null && ticket == null) {
          return json({'code': 'HUMAN_CHECK_REQUIRED', 'detail': '확인'}, 403);
        }
        if (answer is Exception) throw answer;
        return answer ??
            json({
              'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
              'member': {'nickname': '새회원'},
            }, 201);
      },
    }, login: false);
    await show(
        tester,
        humanCheck == null
            ? RegisterScreen(key: UniqueKey(), session: session)
            : RegisterScreen(
                key: UniqueKey(), session: session, humanCheck: humanCheck));
    return sent;
  }

  /// 맨 아래까지 내려 "가입하기"를 누릅니다.
  Future<void> submit(WidgetTester tester) async {
    await tester.scrollUntilVisible(join, 300,
        scrollable: find.byType(Scrollable).first);
    await tester.tap(join);
    await tester.pumpAndSettle();
  }

  Future<void> agreeAll(WidgetTester tester) async {
    await tester.ensureVisible(find.textContaining('전체 동의'));
    await tester.tap(find.textContaining('전체 동의'));
    await tester.pump();
  }

  const good = {
    '아이디': 'newbie',
    '비밀번호': 'Pass!word1',
    '닉네임': '새회원',
    '이메일': 'new@a.com',
  };

  Future<void> fill(WidgetTester tester,
      [Map<String, String> texts = good]) async {
    for (final MapEntry(key: title, value: text) in texts.entries) {
      await tester.enterText(box(title), text);
    }
    await tester.pumpAndSettle();
  }

  testWidgets('가입: 서버가 준 약관을 보이고, 전체 동의면 받을 방법까지 골라 보낸다', (tester) async {
    final sent = await open(tester);
    await fill(tester);
    expect(find.text('보기'), findsNWidgets(4)); // 약관 3 + 개인정보처리방침
    await agreeAll(tester);
    await submit(tester);
    expect(sent.single, {
      'username': 'newbie',
      'password': 'Pass!word1',
      'passwordConfirm': 'Pass!word1',
      'nickname': '새회원',
      'email': 'new@a.com',
      'agreeTerms': true,
      'agreeCollection': true,
      'over14': true,
      'optionalConsents': ['marketing'],
      'channels': ['notification', 'message'],
      'deviceName': 'Android',
    });
  });

  /// 확인 창 속의 가짜 화면: 누르면 확인된 것으로 칩니다.
  Widget fakeCheck(Uri page, ValueChanged<String> onTicket, VoidCallback _) =>
      TextButton(
        onPressed: () => onTicket('표'),
        child: Text('확인 ${page.path}'),
      );

  testWidgets('가입: 사이트가 사람 확인을 켰으면 창이 뜨고, 확인되면 바로 가입된다', (tester) async {
    final tickets = <String?>[];
    final sent = await open(tester, humanCheck: fakeCheck, tickets: tickets);
    await fill(tester);
    await agreeAll(tester);
    await submit(tester);
    expect(find.text('사람인지 확인해 주세요'), findsOneWidget);
    expect(sent, hasLength(1));

    await tester.tap(find.text('확인 /challenge/app'));
    await tester.pumpAndSettle();
    expect(find.text('사람인지 확인해 주세요'), findsNothing);
    expect(tickets, [null, '표']);
    expect(sent.last, sent.first);
    expect(find.byType(RegisterScreen), findsNothing);
  });

  testWidgets('가입: 확인 창을 닫으면 쓴 것이 그대로 있고 가입하지 않는다', (tester) async {
    final sent = await open(tester, humanCheck: fakeCheck);
    await fill(tester);
    await agreeAll(tester);
    await submit(tester);
    await tester.tap(find.byTooltip('닫기'));
    await tester.pumpAndSettle();
    expect(sent, hasLength(1));
    expect(find.text('확인'), findsNothing); // 서버가 준 거절 문장
    expect(inBox('아이디', 'newbie'), findsOneWidget);
    await submit(tester);
    expect(find.text('사람인지 확인해 주세요'), findsOneWidget);
  });

  testWidgets('가입: 확인한 뒤 다른 까닭으로 거절되면 고쳐 보낼 때 또 확인하지 않는다', (tester) async {
    final tickets = <String?>[];
    await open(
      tester,
      humanCheck: fakeCheck,
      tickets: tickets,
      answer: json({
        'errors': {
          'nickname': ['이미 쓰는 닉네임입니다.'],
        },
      }, 400),
    );
    await fill(tester);
    await agreeAll(tester);
    await submit(tester);
    await tester.tap(find.text('확인 /challenge/app'));
    await tester.pumpAndSettle();
    expect(find.text('이미 쓰는 닉네임입니다.'), findsOneWidget);
    await submit(tester);
    expect(find.text('사람인지 확인해 주세요'), findsNothing);
    expect(tickets, [null, '표', '표']);
  });

  testWidgets('가입: 확인 화면을 열지 못하면 까닭을 보인다', (tester) async {
    await open(
      tester,
      humanCheck: (_, __, onFailed) =>
          TextButton(onPressed: onFailed, child: const Text('끊김')),
    );
    await fill(tester);
    await agreeAll(tester);
    await submit(tester);
    await tester.tap(find.text('끊김'));
    await tester.pumpAndSettle();
    expect(find.textContaining('확인 화면을 열지 못했습니다.'), findsOneWidget);
  });

  test('사람 확인: 확인 화면이 준 티켓만 읽는다', () {
    expect(readHumanTicket('{"type":"human","ticket":"1.a"}'), '1.a');
    for (final other in [
      '',
      'x',
      '[]',
      '{"type":"human"}',
      '{"type":"human","ticket":""}',
      '{"type":"saved","ticket":"1.a"}',
    ]) {
      expect(readHumanTicket(other), isNull, reason: other);
    }
  });

  testWidgets('가입: 빠진 필수 동의는 보내지 않고 알린다', (tester) async {
    final sent = await open(tester);
    await fill(tester);
    await submit(tester);
    expect(find.text('만 14세 이상만 가입할 수 있습니다.'), findsOneWidget);
    await tester.tap(find.textContaining('만 14세 이상입니다'));
    await tester.pumpAndSettle();
    expect(find.text('만 14세 이상만 가입할 수 있습니다.'), findsNothing);
    await submit(tester);
    expect(find.text('이용약관에 동의해 주세요.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('가입: 칸을 떠날 때 틀렸으면 규칙 자리에 이유가 나오고, 고치는 대로 바뀐다', (tester) async {
    await open(tester);
    const rule = '8~72자, 영문·숫자·특수문자 포함';
    await fill(tester, {'비밀번호': 'abcdefgh'});
    expect(inBox('비밀번호', rule), findsOneWidget, reason: '쓰는 동안에는 알리지 않음');
    await tester.tap(box('아이디'));
    await tester.pumpAndSettle();
    expect(inBox('비밀번호', '비밀번호에 더 필요한 것: 숫자, 특수문자'), findsOneWidget);
    await fill(tester, {'비밀번호': 'abcdefgh1'});
    expect(inBox('비밀번호', '비밀번호에 더 필요한 것: 특수문자'), findsOneWidget);
    await fill(tester, {'비밀번호': 'abcdefgh1!'});
    expect(inBox('비밀번호', rule), findsOneWidget);

    // 비워 둔 칸을 지나가는 것은 틀린 것이 아닙니다.
    await tester.tap(box('닉네임'));
    await tester.pumpAndSettle();
    expect(inBox('아이디', '영문 소문자·숫자·점·밑줄·하이픈, 4~50자'), findsOneWidget);
  });

  testWidgets('가입: 비었거나 틀린 칸이 있으면 보내지 않고 첫 칸으로 데려간다', (tester) async {
    final sent = await open(tester);
    await fill(tester, {'닉네임': '가', '이메일': 'new'});
    await agreeAll(tester);
    await submit(tester);
    expect(sent, isEmpty);
    expect(inBox('아이디', '아이디를 입력하세요.').hitTestable(), findsOneWidget);
    expect(inBox('비밀번호', '비밀번호를 입력하세요.'), findsOneWidget);
    expect(inBox('닉네임', '닉네임은 2~30자여야 합니다.'), findsOneWidget);
    expect(inBox('이메일', '올바른 이메일 형식이 아닙니다.'), findsOneWidget);

    await fill(tester);
    expect(find.text('아이디를 입력하세요.'), findsNothing);
    await submit(tester);
    expect(sent, hasLength(1));
  });

  testWidgets('가입: 비밀번호는 한 칸이고 처음부터 보이며, 눈 단추로 가린다', (tester) async {
    await open(tester);
    bool hidden() => tester.widget<TextField>(box('비밀번호')).obscureText;
    expect(box('비밀번호 확인'), findsNothing);
    expect(hidden(), isFalse);
    await tester.tap(find.byTooltip('비밀번호 숨기기'));
    await tester.pump();
    expect(hidden(), isTrue);
  });

  testWidgets('가입: 쓴 글자를 볼 수 없는 사이트에서는 비밀번호를 한 번 더 쓴다', (tester) async {
    final sent = await open(tester, reveal: false);
    await fill(tester, {...good, '비밀번호 확인': 'Pass!word2'});
    expect(tester.widget<TextField>(box('비밀번호')).obscureText, isTrue);
    await agreeAll(tester);
    await submit(tester);
    expect(inBox('비밀번호 확인', '비밀번호가 서로 다릅니다.'), findsOneWidget);
    expect(sent, isEmpty);

    // 비밀번호 쪽을 고쳐도 됩니다.
    await fill(tester, {'비밀번호': 'Pass!word2'});
    expect(find.text('비밀번호가 서로 다릅니다.'), findsNothing);
    await submit(tester);
    expect(sent.single['passwordConfirm'], 'Pass!word2');
  });

  testWidgets('가입: 키보드의 "다음"은 눈 단추가 아니라 다음 칸으로 가고, 아이디는 영문 자판이다',
      (tester) async {
    await open(tester);
    await tester.tap(box('아이디'));
    await tester.pump();
    Map keyboard() => tester.testTextInput.setClientArgs!;
    expect(
        (keyboard()['inputType'] as Map)['name'], endsWith('visiblePassword'));
    for (final next in ['비밀번호', '닉네임', '이메일']) {
      expect(keyboard()['inputAction'], 'TextInputAction.next');
      await tester.testTextInput.receiveAction(TextInputAction.next);
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(box(next)).focusNode!.hasFocus, isTrue,
          reason: next);
    }
    expect(keyboard()['inputAction'], 'TextInputAction.done');
  });

  testWidgets('가입: 서버가 거절한 이유도 그 칸 밑에 나오고, 고치면 규칙으로 돌아온다', (tester) async {
    const taken = '이미 사용 중인 아이디입니다.';
    const away = '메일을 받을 수 없는 주소입니다.';
    await open(tester,
        answer: json({
          'detail': '요청 필드 검증에 실패했습니다.',
          'errors': {
            'username': [taken],
            'email': [away],
          }
        }, 409));
    await fill(tester);
    await agreeAll(tester);
    await submit(tester);
    // 맨 아래의 "가입하기"를 눌렀어도 첫 틀린 칸이 보입니다.
    expect(inBox('아이디', taken).hitTestable(), findsOneWidget);
    expect(inBox('이메일', away), findsOneWidget);
    expect(inBox('닉네임', '2~30자'), findsOneWidget);
    expect(find.text('요청 필드 검증에 실패했습니다.'), findsNothing);

    await fill(tester, {'아이디': 'other'});
    expect(inBox('아이디', '영문 소문자·숫자·점·밑줄·하이픈, 4~50자'), findsOneWidget);
    expect(inBox('이메일', away), findsOneWidget);
  });

  testWidgets('가입: 칸이 아닌 이유는 "가입하기" 위에 그대로 보인다', (tester) async {
    Future<void> refused(Object answer) async {
      await open(tester, answer: answer);
      await fill(tester);
      await agreeAll(tester);
      await submit(tester);
    }

    for (final (answer, reason) in [
      (json({'detail': '지금은 가입을 받지 않습니다.'}, 403), '지금은 가입을 받지 않습니다.'),
      (http.ClientException('no network'), '서버에 연결하지 못했습니다.'),
    ]) {
      await refused(answer);
      expect(find.textContaining(reason).hitTestable(), findsOneWidget);
    }
    // 칸과 칸이 아닌 이유가 함께 오면 둘 다 잃지 않습니다.
    await refused(json({
      'errors': {
        'email': ['이미 가입한 이메일입니다.'],
        'over14': ['만 14세 이상만 가입할 수 있습니다.'],
      }
    }, 400));
    expect(inBox('이메일', '이미 가입한 이메일입니다.'), findsOneWidget);
    expect(find.text('만 14세 이상만 가입할 수 있습니다.'), findsOneWidget);
  });

  testWidgets('선택 동의: 마케팅을 끄면 받을 방법도 비우고, 화면을 열 때의 값과 함께 저장한다', (tester) async {
    final sent = <String>[];
    final consent = {
      'document': {'id': 'marketing', 'title': '마케팅 정보 수신 동의'},
      'agreed': true,
      'channels': [
        {'id': 'notification', 'label': '알림', 'chosen': true},
        {'id': 'message', 'label': '쪽지', 'chosen': false},
      ],
    };
    final session = await sessionWith({
      'GET /api/v1/me/profile': {
        'consents': [consent]
      },
      'PUT /api/v1/me/consents': {'consents': <Object>[]},
    }, sent: sent);
    await show(tester,
        ConsentsScreen(session: session, consents: [MyConsent.from(consent)]));
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text('저장'));
    await tester.pumpAndSettle();
    expect(
        sent.single,
        endsWith('{"agreed":[],"channels":[],'
            '"agreedBefore":["marketing"],"channelsBefore":["notification"]}'));
  });
}
