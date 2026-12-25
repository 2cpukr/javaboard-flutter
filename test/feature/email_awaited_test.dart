import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/account_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/home_shell.dart';
import 'package:javaboard_app/widgets/comment_box.dart';

import '../support/fake_server.dart';

/// 이메일 인증을 켠 사이트: 인증할 때까지 무엇이 남았는지 내 정보와 댓글 자리에서 알립니다.
void main() {
  const title = '이메일 인증이 남았습니다';
  const line = '이메일 인증을 마치면 댓글을 쓸 수 있습니다.';
  const resend = '인증 메일 다시 보내기';
  const awaited = {'email': 'me@a.com', 'cancelDate': '2027-01-24'};

  /// [emailVerification]이 이런 회원으로 로그인한 세션. 서버의 답은 [answers]에 더하거나 바꿉니다.
  Future<Session> member(Map<String, Object?> answers,
      {Object? emailVerification = awaited, List<String>? sent}) {
    final me = {'nickname': '나', 'emailVerification': emailVerification};
    answers['GET /api/v1/me'] ??= me;
    answers['POST /api/v1/auth/login'] = {
      'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
      'member': me,
    };
    return sessionWith(answers, sent: sent);
  }

  const verified = {'nickname': '나', 'emailVerification': null};

  testWidgets('내 정보: 맨 위에 어느 메일을 언제까지 인증하는지 보이고, 인증하고 탭을 열면 없어진다',
      (tester) async {
    phone(tester);
    final answers = <String, Object?>{};
    await show(
        tester, HomeShell(session: await member(answers), initialTab: 4));
    expect(tester.getCenter(find.text(title)).dy,
        lessThan(tester.getCenter(find.text('계정 정보')).dy));
    expect(find.text('me@a.com 주소로 보낸 메일의 링크를 누르면 글·댓글·쪽지를 쓸 수 있습니다.'),
        findsOneWidget);
    expect(find.text('2027-01-24까지 인증하지 않으면 가입이 취소됩니다.'), findsOneWidget);

    answers['GET /api/v1/me'] = verified;
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('내 정보'));
    await tester.pumpAndSettle();
    expect(find.text('계정 정보'), findsOneWidget);
    expect(find.text(title), findsNothing);
  });

  testWidgets('내 정보: 가입이 취소되지 않는 회원에게는 날짜를, 인증한 회원에게는 카드를 보이지 않는다',
      (tester) async {
    phone(tester);
    for (final (state, card) in [
      ({'email': 'me@a.com', 'cancelDate': null}, findsOneWidget),
      (null, findsNothing),
    ]) {
      final session = await member({}, emailVerification: state);
      await show(
          tester, HomeShell(key: UniqueKey(), session: session, initialTab: 4));
      expect(find.text(title), card);
      expect(find.textContaining('가입이 취소됩니다'), findsNothing);
    }
  });

  testWidgets('인증 메일 다시 보내기: 보냈는지, 왜 못 보냈는지 알리고, 이미 인증했으면 안내를 없앤다',
      (tester) async {
    phone(tester);
    const path = 'POST /api/v1/me/email-verification';
    final sent = <String>[];
    final answers = <String, Object?>{path: json(null, 202)};
    await show(tester,
        HomeShell(session: await member(answers, sent: sent), initialTab: 4));
    Future<void> press(String told) async {
      await tester.tap(find.text(resend));
      await tester.pumpAndSettle();
      expect(find.text(told), findsOneWidget);
      // 다음 말은 앞의 말이 사라진 뒤에 나옵니다.
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
    }

    await press('인증 메일을 다시 보냈습니다.');
    expect(sent.single.trim(), path);
    answers[path] = json({'detail': '지금은 인증 메일을 보낼 수 없습니다.'}, 429);
    await press('지금은 인증 메일을 보낼 수 없습니다.');
    expect(find.text(title), findsOneWidget);

    answers[path] = json({'detail': '인증할 이메일이 없습니다.'}, 400);
    answers['GET /api/v1/me'] = verified;
    await press('인증할 이메일이 없습니다.');
    expect(find.text(title), findsNothing);
  });

  testWidgets('글 보기: 댓글 칸 자리에 이유가 있고, 인증하고 앱으로 돌아오면 바로 댓글 칸이 나온다',
      (tester) async {
    phone(tester);
    var canComment = false;
    final answers = <String, Object?>{
      'GET /api/v1/boards/free/articles/7': (http.Request _) => {
            'article': {'id': 7, 'title': '글 제목', 'content': '본문'},
            'permissions': {'comment': canComment},
            'comments': {
              'items': <Object>[],
              'count': 0,
              'pages': {'current': 1, 'total': 1}
            },
          },
    };
    final session = await member(answers);
    await show(tester, HomeShell(session: session));
    tester.state<NavigatorState>(find.byType(Navigator)).push(MaterialPageRoute(
        builder: (_) =>
            ArticleScreen(session: session, boardCode: 'free', articleId: 7)));
    await tester.pumpAndSettle();
    expect(find.text(line), findsOneWidget);
    expect(find.text(resend), findsOneWidget);
    expect(find.byType(CommentBox), findsNothing);

    // 아직 인증하지 않고 돌아오면 그대로입니다.
    await leaveApp(tester);
    await comeBack(tester);
    expect(find.text(line), findsOneWidget);

    await leaveApp(tester);
    canComment = true;
    answers['GET /api/v1/me'] = verified;
    await comeBack(tester);
    expect(find.byType(CommentBox), findsOneWidget);
    expect(find.text(line), findsNothing);
  });

  testWidgets('글 보기: 인증한 회원이 댓글을 쓸 수 없는 게시판에서는 인증 이야기를 하지 않는다', (tester) async {
    phone(tester);
    final session = await member({
      'GET /api/v1/boards/free/articles/7': {
        'article': {'id': 7, 'title': '글 제목', 'content': '본문'},
        'permissions': {'comment': false},
      },
    }, emailVerification: null);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    expect(find.text('본문', findRichText: true), findsOneWidget);
    expect(find.text(line), findsNothing);
  });

  testWidgets('이메일을 바꾸면 새 이메일을 인증해야 하는지 다시 본다', (tester) async {
    phone(tester, size: const Size(600, 2400));
    final profile = {
      'profile': {
        'username': 'me',
        'nickname': '나',
        'email': 'me@a.com',
        'hasPassword': true
      },
    };
    final answers = <String, Object?>{
      'GET /api/v1/me/profile': profile,
      'PUT /api/v1/me/profile': {'profile': profile},
    };
    final session = await member(answers, emailVerification: null);
    await show(tester, AccountScreen(session: session));
    answers['GET /api/v1/me'] = {
      'nickname': '나',
      'emailVerification': {'email': 'new@a.com', 'cancelDate': null},
    };
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();
    expect(session.emailAwaited, isNull, reason: '이메일을 바꾸지 않았으면 묻지 않음');
    await tester.enterText(
        find.widgetWithText(TextField, 'me@a.com'), 'new@a.com');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();
    expect(session.emailAwaited, (email: 'new@a.com', cancelDate: null));
  });
}
