import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/board/board_models.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

/// 댓글 쓰기: 보낸 댓글을 찾아 보이고, 쓰던 댓글을 잃지 않습니다.
void main() {
  final box = find.byType(TextField);

  /// 글 하나를 앞 화면 위에 엽니다(뒤로 갈 곳이 있게).
  Future<FakeServer> open(WidgetTester tester,
      {int comments = 3,
      bool secretShared = false,
      Map<String, Object?> answers = const {}}) async {
    phone(tester);
    final server = FakeServer(comments: comments, commentsPerPage: 50)
      ..secretComments.add(2);
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'board': {
          'secretMode': 'OPTIONAL',
          'listScope': 'ALL',
          'secretCommentsShared': secretShared,
          'commentPhotos': true,
          'commentVideos': true
        },
        'permissions': {'comment': true},
      },
      ...answers,
    }, server: server);
    await show(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => ArticleScreen(
                        session: session,
                        boardCode: 'free',
                        boardName: '자유게시판',
                        fromList: true,
                        articleId: 7))),
                child: const Text('앞 화면'))));
    await tester.tap(find.text('앞 화면'));
    await tester.pumpAndSettle();
    return server;
  }

  Future<void> send(WidgetTester tester, String text) async {
    await tester.enterText(box, text);
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pumpAndSettle();
  }

  testWidgets('보낸 댓글이 뒤쪽 쪽에 실려도 찾아가 보인다', (tester) async {
    final server = await open(tester, comments: 120);
    expect(find.text('댓글 내용 121'), findsNothing);
    server.asked.clear();
    await send(tester, '잘 읽었습니다');
    expect(find.text('댓글 내용 121').hitTestable(), findsOneWidget);
    expect(server.asked.where((a) => a.contains('/articles/7')), [
      'POST /api/v1/boards/free/articles/7/comments',
      'GET /api/v1/boards/free/articles/7',
      'GET /api/v1/boards/free/articles/7/comments?page=2',
      'GET /api/v1/boards/free/articles/7/comments?page=3',
    ]);
    // 자판은 내려가고 칸은 비어 있습니다.
    final field = tester.widget<TextField>(box);
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isFalse);
  });

  testWidgets('보낸 댓글을 보이는 동안 인터넷이 끊겨 글을 다시 받지 못하면 그렇다고 알린다', (tester) async {
    final server = await open(tester);
    await send(tester, '잘 읽었습니다');
    server.wait = (_) async => throw http.ClientException('끊김');
    final pull =
        tester.state<RefreshIndicatorState>(find.byType(RefreshIndicator));
    unawaited(pull.show());
    await tester.pumpAndSettle();
    expect(find.textContaining('서버에 연결하지 못했습니다'), findsOneWidget);
    // 댓글을 찾아 두던 3초가 다 지나도 다른 오류가 없습니다.
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('보내지 못한 댓글은 칸에 남는다', (tester) async {
    await open(tester, answers: {
      'POST /api/v1/boards/free/articles/7/comments':
          json({'detail': '잠시 뒤에 다시 써 주세요.'}, 429),
    });
    await send(tester, '잘 읽었습니다');
    expect(find.text('잠시 뒤에 다시 써 주세요.'), findsOneWidget);
    expect(find.text('잘 읽었습니다'), findsOneWidget);
  });

  testWidgets('쓰던 댓글은 답글을 눌러도 남고, 뒤로 가면 버릴지 묻는다', (tester) async {
    await open(tester);
    await tester.enterText(box, '쓰던 말');
    await tester.ensureVisible(wordBox('댓글').at(1));
    await tester.pumpAndSettle();
    await tester.tap(wordBox('댓글').at(1));
    await tester.pumpAndSettle();
    expect(find.text('회원2님에게 댓글'), findsOneWidget);
    expect(find.text('쓰던 말'), findsOneWidget);
    expect(tester.widget<TextField>(box).focusNode!.hasFocus, isTrue);

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('쓰던 댓글을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();
    expect(find.text('쓰던 말'), findsOneWidget);
    // 글 목록으로 돌아가는 게시판 이름을 눌러도 묻습니다.
    await tester.tap(find.text('자유게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.text('앞 화면'), findsOneWidget);

    // 아무것도 쓰지 않았으면 묻지 않습니다.
    await tester.tap(find.text('앞 화면'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ArticleScreen), findsNothing);
  });

  testWidgets('답글을 누르면 자판이 올라와도 답할 댓글이 댓글 칸 위에 보인다', (tester) async {
    await open(tester, comments: 30);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 800);
    await tester.pumpAndSettle();
    final reply = wordBox('댓글');
    await tester.scrollUntilVisible(find.text('댓글 내용 20'), 200,
        scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    // 화면에 보이는 가장 아래 댓글.
    final last = reply
        .evaluate()
        .where((e) =>
            tester.getBottomLeft(find.byWidget(e.widget)).dy <
            tester.getTopLeft(box).dy)
        .last;
    await tester.tap(find.byWidget(last.widget));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    final to = tester
        .widgetList<Text>(find.textContaining('님에게 댓글'))
        .single
        .data!
        .replaceAll(RegExp(r'\D'), '');
    final about = find.text('댓글 내용 $to').hitTestable();
    expect(about, findsOneWidget);
    expect(tester.getBottomLeft(about).dy,
        lessThan(tester.getTopLeft(find.text('회원$to님에게 댓글')).dy));
    await tester.pump(const Duration(seconds: 3));
  });

  testWidgets('댓글을 비밀 댓글로만 고쳐 저장하면, 뒤로 갈 때 묻지 않는다', (tester) async {
    await open(tester,
        answers: {'PUT /api/v1/boards/free/articles/7/comments/4': null});
    await send(tester, '잘 읽었습니다');
    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(PopupMenuItem<String>, '수정'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('비밀글로 쓰기'));
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(CommentBox), matching: find.byTooltip('수정')));
    await tester.pumpAndSettle();
    expect(find.text('댓글 수정'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(ArticleScreen), findsNothing);
  });

  testWidgets('쓰는 동안에는 글자가 화면 폭을 다 쓰고, 아이콘은 아래 줄에 있다', (tester) async {
    await open(tester);
    final before = tester.getSize(box).width;
    await tester.tap(box);
    await tester.pumpAndSettle();
    expect(tester.getSize(box).width, greaterThan(before * 2));
    expect(tester.getSize(box).width, greaterThan(360));
    for (final icon in ['사진 넣기', '동영상 링크 넣기', '비밀글로 쓰기', '댓글']) {
      expect(tester.getTopLeft(find.byTooltip(icon)).dy,
          greaterThanOrEqualTo(tester.getBottomLeft(box).dy));
    }
  });

  Future<void> reply(WidgetTester tester, int at) async {
    await tester.ensureVisible(wordBox('댓글').at(at));
    await tester.pumpAndSettle();
    await tester.tap(wordBox('댓글').at(at));
    await tester.pumpAndSettle();
  }

  testWidgets('비밀 댓글을 글쓴이도 보는 게시판은 볼 사람을 알리고, 비밀 댓글의 답글은 비밀글로 시작한다',
      (tester) async {
    await open(tester, secretShared: true);
    expect(find.text('댓글을 입력하세요'), findsOneWidget);
    await tester.tap(find.byTooltip('비밀글로 쓰기'));
    await tester.pump();
    expect(find.text('나와 관리자만 봅니다'), findsOneWidget, reason: '내 글');
    await tester.tap(find.byTooltip('비밀글 끄기'));
    await tester.pump();

    await reply(tester, 1);
    expect(find.byTooltip('비밀글 끄기'), findsOneWidget);
    expect(find.text('나와 회원2님, 관리자만 봅니다'), findsOneWidget);
    // 보통 댓글의 답글로 바꾸거나 그만두면 도로 꺼집니다.
    await reply(tester, 2);
    expect(find.byTooltip('비밀글로 쓰기'), findsOneWidget);
    await reply(tester, 1);
    await tester.tap(find.byTooltip('취소'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('비밀글로 쓰기'), findsOneWidget);
  });

  test('남의 글에서는 글쓴이도 본다고 알린다', () {
    const shared = BoardInfo(secretCommentsShared: true);
    expect(shared.secretReaders(ownPost: false), '나와 글쓴이, 관리자만 봅니다');
    expect(shared.secretReaders(ownPost: true), '나와 관리자만 봅니다');
    expect(const BoardInfo().secretReaders(ownPost: false), '나와 관리자만 봅니다');
  });

  testWidgets('댓글 쓴 사람만 보는 게시판은 비밀 댓글의 답글도 보통 댓글로 시작한다', (tester) async {
    await open(tester);
    await reply(tester, 1);
    await tester.tap(find.byTooltip('비밀글로 쓰기'));
    await tester.pump();
    expect(find.text('나와 관리자만 봅니다'), findsOneWidget);
  });
}
