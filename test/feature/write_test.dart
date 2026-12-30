import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/auth/find_account_screen.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/board/comment_row.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/auth_image.dart';
import 'package:javaboard_app/widgets/form_parts.dart';

import '../support/fake_server.dart' show json, phone, signedIn;

Map<String, dynamic> _article({
  bool mine = false,
  String? html,
  Map<String, dynamic>? attachments,
  List<Map<String, dynamic>> comments = const [],
}) =>
    {
      'article': {
        'id': 12,
        'title': '제목',
        'content': '본문',
        'contentHtml': html,
        'author': '글쓴이',
        'writtenAt': '2026-12-20',
        'views': 3,
        'mine': mine,
        'canReply': true,
        'secret': false,
      },
      'permissions': {'comment': true, 'reply': true},
      'attachments': attachments,
      'comments': {
        'items': comments,
        'count': comments.length,
        'pages': {'current': 1, 'total': 1},
      },
    };

const _board = {
  'board': {'secretMode': 'OPTIONAL', 'listScope': 'ALL'},
  'permissions': {'write': true, 'reply': true, 'comment': true},
  'postForm': true,
};

void main() {
  testWidgets('글쓰기: 제목·내용·비밀글을 보내고 새 글 번호를 돌려준다', (tester) async {
    http.Request? sent;
    final session = await signedIn((req) async {
      sent = req;
      return json({'id': 77}, 201);
    });
    int? result;
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async => result = await Navigator.of(context).push<int>(
              MaterialPageRoute(
                  builder: (_) => ArticleWriteScreen(
                      session: session,
                      boardCode: 'free',
                      board: BoardInfo.from(_board)))),
          child: const Text('열기'),
        ),
      ),
    ));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pump();
    expect(find.text('제목과 내용을 입력해 주세요.'), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField).first, '새 글');
    await tester.enterText(find.byType(TextField).last, '안녕하세요');
    await tester.tap(find.text('비밀글'));
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    expect(sent!.method, 'POST');
    expect(sent!.url.path, '/api/v1/boards/free/articles');
    expect(jsonDecode(sent!.body),
        {'title': '새 글', 'content': '안녕하세요', 'secret': true});
    expect(result, 77);
  });

  testWidgets('글쓰기: 투표를 넣어 제목 아래에서 고치고 빼고, 글과 함께 보낸다', (tester) async {
    phone(tester);
    http.Request? sent;
    final session = await signedIn((req) async {
      sent = req;
      return json({'id': 77}, 201);
    });
    Future<void> write(Map<String, dynamic> board,
        {ArticleDetail? editing}) async {
      await tester.pumpWidget(MaterialApp(
          home: ArticleWriteScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'free',
              editing: editing,
              board: BoardInfo.from(board))));
      await tester.pumpAndSettle();
    }

    final polls = {
      ..._board,
      'board': {'secretMode': 'NONE', 'listScope': 'ALL', 'polls': true},
    };
    await write(_board);
    expect(find.byTooltip('투표'), findsNothing);
    await write(polls, editing: ArticleDetail.from(_article(mine: true)));
    expect(find.byTooltip('투표'), findsNothing, reason: '올린 글에는 새로 못 넣음');

    await write(polls);
    await tester.enterText(find.byType(TextField).first, '모임');
    await tester.enterText(find.byType(TextField).last, '골라 주세요');
    await tester.pump();
    await tester.tap(find.byTooltip('투표'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '어디서 볼까요?');
    tester
        .widget<DateTimeField>(find
            .byWidgetPredicate((w) => w is DateTimeField && w.label == '마감 일시'))
        .controller
        .text = '2030-01-02T18:30';
    for (final (at, option) in ['용산', '판교'].indexed) {
      final box = find.widgetWithText(TextField, '항목 ${at + 1}');
      await tester.ensureVisible(box);
      await tester.enterText(box, option);
    }
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    expect(find.text('어디서 볼까요?'), findsOneWidget);
    expect(find.text('항목 2개'), findsOneWidget);
    expect(find.byTooltip('투표'), findsNothing, reason: '한 글에 하나');
    expect(sent, isNull);

    // 누르면 고칩니다.
    await tester.tap(find.text('어디서 볼까요?'));
    await tester.pumpAndSettle();
    expect(find.text('용산'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '어디가 좋을까요?');
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    expect(sent!.url.path, '/api/v1/boards/free/articles');
    expect((jsonDecode(sent!.body) as Map)['poll'], {
      'title': '어디가 좋을까요?',
      'startsAt': '',
      'endsAt': '2030-01-02T18:30',
      'options': ['용산', '판교'],
      'multiple': false,
      'resultVisibility': 'AFTER_VOTE',
    });
  });

  testWidgets('글쓰기: 넣을 것이 여럿이면 버튼 하나에서 골라 넣고, 사다리를 글과 함께 보낸다', (tester) async {
    tester.view.physicalSize = const Size(360, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    http.Request? sent;
    final session = await signedIn((req) async {
      if (req.url.path == '/api/v1/boards/free/giveaway/limits') {
        return json({'minLanes': 2, 'maxLanes': 10, 'pointsOn': false});
      }
      sent = req;
      return json({'id': 77}, 201);
    });
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'free',
            board: BoardInfo.from({
              ..._board,
              'board': {
                'secretMode': 'OPTIONAL',
                'listScope': 'ALL',
                'attachment': true,
                'polls': true,
                'giveaways': true
              },
            }))));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).first, '커피');
    await tester.enterText(find.byType(TextField).last, '타요');
    await tester.pump();
    await tester.tap(find.byTooltip('투표·추첨'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('추첨'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('사다리'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), '커피\n치킨');
    tester
        .widget<DateTimeField>(find.byWidgetPredicate(
            (w) => w is DateTimeField && w.label == '끝나는 일시',
            skipOffstage: false))
        .controller
        .text = '2030-01-02T18:30';
    final days = find.byType(TextField).at(2);
    await tester.ensureVisible(days);
    await tester.enterText(days, '1');
    await tester.tap(find.text('넣기'));
    await tester.pumpAndSettle();
    expect(find.text('추첨: 사다리(커피, 치킨, 꽝 3개)'), findsOneWidget);
    expect(find.text('5명'), findsOneWidget);
    expect(find.byTooltip('투표'), findsOneWidget, reason: '남은 것은 투표뿐');
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    final giveaway = (jsonDecode(sent!.body) as Map)['giveaway'] as Map;
    expect(giveaway['method'], 'LADDER');
    expect(giveaway['winners'], 5);
    expect(giveaway['ladderResults'], '커피\n치킨');
  });

  testWidgets('글쓰기: 쓰던 글이 있으면 뒤로 가기 전에 묻고, 없으면 그냥 나간다', (tester) async {
    final session = await signedIn((req) async => json(null, 204));
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () => Navigator.of(context).push<int>(MaterialPageRoute(
              builder: (_) => ArticleWriteScreen(
                  session: session,
                  boardCode: 'free',
                  board: BoardInfo.from(_board)))),
          child: const Text('열기'),
        ),
      ),
    ));
    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('쓰던 글을 버릴까요?'), findsNothing);
    expect(find.text('열기'), findsOneWidget);

    await tester.tap(find.text('열기'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '오래 쓴 글');
    await tester.pump();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('쓰던 글을 버릴까요?'), findsOneWidget);
    await tester.tap(find.text('계속 쓰기'));
    await tester.pumpAndSettle();
    expect(find.text('오래 쓴 글'), findsOneWidget);

    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('버리기'));
    await tester.pumpAndSettle();
    expect(find.text('열기'), findsOneWidget);
  });

  testWidgets('글쓰기: 자판이 올라와 있어도 오류 안내가 보인다', (tester) async {
    phone(tester);
    tester.view.viewInsets =
        FakeViewPadding(bottom: tester.view.physicalSize.height * 0.4);
    addTearDown(tester.view.resetViewInsets);
    final session = await signedIn((req) async => json(null, 204));
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'free',
            board: BoardInfo.from(_board))));
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    expect(find.text('제목과 내용을 입력해 주세요.').hitTestable(), findsOneWidget);
  });

  testWidgets('글 수정: 편집기 글이면 서식이 사라진다고 알리고 PUT으로 보낸다', (tester) async {
    http.Request? sent;
    final session = await signedIn((req) async {
      sent = req;
      return json(null, 204);
    });
    final editing =
        ArticleDetail.from(_article(mine: true, html: '<p><b>굵게</b> 쓴 글</p>'));
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'free',
            board: const BoardInfo(),
            editing: editing)));
    expect(find.textContaining('서식과 본문 속 사진은 사라집니다'), findsOneWidget);
    expect(find.text('굵게 쓴 글'), findsOneWidget);
    expect(find.text('비밀글'), findsNothing);
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(sent!.method, 'PUT');
    expect(sent!.url.path, '/api/v1/boards/free/articles/12');
  });

  test('첨부와 함께 보내면 article(JSON)과 files 칸으로 나눠 보낸다', () async {
    http.BaseRequest? sent;
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient.streaming((req, body) async {
          sent = req;
          await body.drain<void>();
          return http.StreamedResponse(
              Stream.value(utf8.encode('{"id":5}')), 201);
        }));
    final res = await api
        .sendWithFiles('POST', '/api/v1/boards/free/articles', 'article', {
      'title': 't'
    }, const [
      UploadFile('a.png', [1, 2, 3])
    ]);
    expect(res, {'id': 5});
    final request = sent as http.MultipartRequest;
    expect(request.files.map((f) => f.field), ['article', 'files']);
    expect(request.files.first.contentType.mimeType, 'application/json');
    expect(request.files.last.filename, 'a.png');
  });

  testWidgets('글 보기: 편집기 글의 사진과 첨부 파일이 보이고, 내 글이면 수정·삭제 메뉴', (tester) async {
    final asked = <String>[];
    final session = await signedIn((req) async {
      asked.add('${req.method} ${req.url.path}');
      if (req.url.path.contains('/images/')) {
        return http.Response.bytes([0], 200);
      }
      if (req.method == 'DELETE') return json(null, 204);
      return json(_article(
        mine: true,
        html: '<p>안녕 <strong>굵게</strong></p>'
            '<img src="/api/v1/boards/free/images/3" alt="풍경">',
        attachments: {
          'files': [
            {
              'id': 1,
              'name': '자료.pdf',
              'size': '12KB',
              'downloadUrl': '/api/v1/boards/free/12/files/1'
            }
          ],
          'images': [],
          'imagePosition': 'TOP',
          'canDownload': true,
        },
      ));
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: BoardInfo.from(_board)),
    ));
    await tester.pumpAndSettle();
    expect(find.byType(AuthImage), findsOneWidget);
    expect(asked, contains('GET /api/v1/boards/free/images/3'));
    expect(find.text('자료.pdf'), findsOneWidget);
    expect(find.text('첨부 파일 1'), findsOneWidget);

    // 할 수 있는 것은 모두 글 아래 한 줄의 아이콘으로(웹과 같음).
    expect(find.byTooltip('답글'), findsOneWidget);
    // 글의 답글은 종이, 댓글에 답하는 것은 ↳.
    expect(find.widgetWithIcon(IconButton, Icons.note_add_outlined),
        findsOneWidget);
    expect(find.byTooltip('수정'), findsOneWidget);
    final row = tester.getCenter(find.byTooltip('수정')).dy;
    expect(row, greaterThan(tester.getCenter(find.text('자료.pdf')).dy));
    expect(tester.getCenter(find.byTooltip('답글')).dy, row);
    expect(tester.getCenter(find.byTooltip('삭제')).dy, row);
    await tester.tap(find.byTooltip('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(asked, contains('DELETE /api/v1/boards/free/articles/12'));
  });

  testWidgets('남의 글은 수정·삭제가 없고, 로그인하지 않으면 댓글 칸이 없다', (tester) async {
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((_) async => json(_article()))));
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: const BoardInfo()),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('수정'), findsNothing);
    expect(find.byTooltip('삭제'), findsNothing);
    expect(find.byTooltip('신고'), findsNothing);
    expect(find.text('댓글을 입력하세요'), findsNothing);
  });

  testWidgets('댓글: 그 글을 쓴 사람의 댓글에만 이름 뒤에 점', (tester) async {
    final long = '아주긴닉네임' * 5;
    final session = await signedIn((req) async => json(_article(comments: [
          {'id': 1, 'author': '남', 'writtenAt': '12-20', 'content': '하나'},
          {
            'id': 2,
            'reply': true,
            'author': '쓴이',
            'writtenAt': '12-20',
            'content': '둘',
            'byWriter': true,
          },
          {
            'id': 3,
            'author': long,
            'writtenAt': '12-20',
            'content': '셋',
            'byWriter': true,
          },
        ])));
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: const BoardInfo()),
    ));
    await tester.pumpAndSettle();
    final names = [
      for (final name in ['쓴이', long]) tester.getRect(find.text(name))
    ];
    final marks = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == '글쓴이');
    expect(marks, findsNWidgets(2));
    for (final (i, name) in names.indexed) {
      final mark = tester.getRect(marks.at(i));
      expect(mark.left, moreOrLessEquals(name.right, epsilon: 0.5));
      expect(mark.bottom, lessThan(name.center.dy));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('댓글: 쓰기, 답글, 내 댓글 수정·삭제', (tester) async {
    final sent = <String>[];
    final session = await signedIn((req) async {
      if (req.method != 'GET') {
        sent.add('${req.method} ${req.url.path} ${req.body}');
        return req.method == 'POST' ? json({'id': 9}, 201) : json(null, 204);
      }
      return json(_article(comments: [
        {
          'id': 1,
          'author': '남',
          'writtenAt': '12-20',
          'content': '남의 댓글',
          'canReply': true,
        },
        {
          'id': 2,
          'author': '나',
          'writtenAt': '12-20',
          'content': '내 댓글',
          'mine': true,
        },
      ]));
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: BoardInfo.from(_board)),
    ));
    await tester.pumpAndSettle();
    // 남의 댓글에는 답글 아이콘만, 내 댓글에는 ⋮ 메뉴(수정·삭제).
    final reply = find.descendant(
        of: find.byType(CommentRow), matching: find.byTooltip('답글'));
    expect(reply, findsOneWidget);
    expect(find.byTooltip('댓글 메뉴'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '새 댓글');
    await tester.tap(find.byTooltip('비밀글로 쓰기'));
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pumpAndSettle();
    expect(
        sent.last, contains('POST /api/v1/boards/free/articles/12/comments'));
    expect(jsonDecode(sent.last.split(' ').sublist(2).join(' ')),
        {'content': '새 댓글', 'secret': true});

    await tester.tap(reply);
    await tester.pumpAndSettle();
    expect(find.text('남님에게 댓글'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '답글입니다');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글'));
    await tester.pumpAndSettle();
    expect(sent.last, contains('"parentId":1'));

    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(find.text('댓글 수정'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '고친 댓글');
    await tester.pump();
    await tester.tap(find.descendant(
        of: find.byType(CommentBox), matching: find.byTooltip('수정')));
    await tester.pumpAndSettle();
    expect(sent.last,
        startsWith('PUT /api/v1/boards/free/articles/12/comments/2'));

    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.last,
        startsWith('DELETE /api/v1/boards/free/articles/12/comments/2'));
  });

  testWidgets('글 목록: 글쓰기 버튼은 로그인하고 권한이 있을 때만', (tester) async {
    Future<http.Response> handler(http.Request req) async =>
        req.url.path == '/api/v1/boards/free'
            ? json(_board)
            : json({'rows': [], 'page': 1, 'totalPages': 1});
    final guest = Session(
        ApiClient(baseUrl: 'http://server', client: MockClient(handler)));
    for (final session in [guest, await signedIn(handler)]) {
      await tester.pumpWidget(MaterialApp(
          home: ArticleListScreen(
              key: UniqueKey(),
              session: session,
              board: const BoardItem('free', '자유'))));
      await tester.pumpAndSettle();
      expect(find.byTooltip('글쓰기'),
          session.signedIn ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('비밀번호 찾기: 아이디와 이메일을 보내고 안내를 보여 준다', (tester) async {
    http.Request? sent;
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent = req;
          return json(null, 202);
        })));
    await tester.pumpWidget(
        MaterialApp(home: FindAccountScreen(session: session, password: true)));
    await tester.enterText(find.byType(TextField).first, 'me');
    await tester.enterText(find.byType(TextField).last, 'me@a.com');
    await tester.tap(find.widgetWithText(FilledButton, '비밀번호 찾기'));
    await tester.pumpAndSettle();
    expect(sent!.url.path, '/api/v1/auth/find-password');
    expect(jsonDecode(sent!.body), {'username': 'me', 'email': 'me@a.com'});
    expect(find.text('로그인으로 돌아가기'), findsOneWidget);
  });

  testWidgets('점검 중이면 안내문만, 꼭 업데이트해야 하면 업데이트 안내만 보인다', (tester) async {
    for (final (info, text) in [
      (
        {'maintenance': true, 'maintenanceMessage': '새벽 2시까지 점검합니다.'},
        '새벽 2시까지 점검합니다.'
      ),
      (
        {
          'updateRequired': true,
          'androidStoreUrl': 'https://play.google.com/a'
        },
        '업데이트가 필요합니다'
      ),
    ]) {
      final session = Session(ApiClient(
          baseUrl: 'http://server',
          client: MockClient((_) async => json(info))));
      await session.loadAppInfo();
      await tester.pumpWidget(JavaboardApp(key: UniqueKey(), session: session));
      await tester.pump();
      expect(find.text(text), findsOneWidget);
      expect(find.text('javaboard'), findsNothing);
      expect(find.text('다시 확인'), findsOneWidget);
    }
  });
}
