import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/article_write_screen.dart';
import 'package:javaboard_app/screens/find_account_screen.dart';
import 'package:javaboard_app/screens/login_screen.dart';
import 'package:javaboard_app/screens/notifications_screen.dart';
import 'package:javaboard_app/widgets/auth_image.dart';

import '../support/fake_server.dart' show phone;

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

const _tokens = {'accessToken': 'a', 'refreshToken': 'r'};
const _member = {'nickname': '나'};

/// 로그인한 세션(로그인 요청까지 [handler]가 받습니다).
Future<Session> _signedIn(
    Future<http.Response> Function(http.Request) handler) async {
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async => req.url.path == '/api/v1/auth/login'
          ? _json({'tokens': _tokens, 'member': _member})
          : handler(req))));
  await session.login('me', 'pw');
  return session;
}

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
    final session = await _signedIn((req) async {
      sent = req;
      return _json({'id': 77}, 201);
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
    await tester.tap(find.text('올리기'));
    await tester.pump();
    expect(find.text('제목과 내용을 입력해 주세요.'), findsOneWidget);
    expect(sent, isNull);

    await tester.enterText(find.byType(TextField).first, '새 글');
    await tester.enterText(find.byType(TextField).last, '안녕하세요');
    await tester.tap(find.text('비밀글'));
    await tester.tap(find.text('올리기'));
    await tester.pumpAndSettle();
    expect(sent!.method, 'POST');
    expect(sent!.url.path, '/api/v1/boards/free/articles');
    expect(jsonDecode(sent!.body),
        {'title': '새 글', 'content': '안녕하세요', 'secret': true});
    expect(result, 77);
  });

  testWidgets('글쓰기: 쓰던 글이 있으면 뒤로 가기 전에 묻고, 없으면 그냥 나간다', (tester) async {
    final session = await _signedIn((req) async => _json(null, 204));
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
    final session = await _signedIn((req) async => _json(null, 204));
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'free',
            board: BoardInfo.from(_board))));
    await tester.tap(find.text('올리기'));
    await tester.pumpAndSettle();
    expect(find.text('제목과 내용을 입력해 주세요.').hitTestable(), findsOneWidget);
  });

  testWidgets('글 수정: 편집기 글이면 서식이 사라진다고 알리고 PUT으로 보낸다', (tester) async {
    http.Request? sent;
    final session = await _signedIn((req) async {
      sent = req;
      return _json(null, 204);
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
    await tester.tap(find.text('저장'));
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
    final session = await _signedIn((req) async {
      asked.add('${req.method} ${req.url.path}');
      if (req.url.path.contains('/images/')) {
        return http.Response.bytes([0], 200);
      }
      if (req.method == 'DELETE') return _json(null, 204);
      return _json(_article(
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

    await tester.tap(find.byTooltip('글 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('답글 쓰기'), findsOneWidget);
    expect(find.text('수정'), findsOneWidget);
    await tester.tap(find.text('삭제'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(asked, contains('DELETE /api/v1/boards/free/articles/12'));
  });

  testWidgets('남의 글은 수정·삭제가 없고, 로그인하지 않으면 댓글 칸이 없다', (tester) async {
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((_) async => _json(_article()))));
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: const BoardInfo()),
    ));
    await tester.pumpAndSettle();
    expect(find.byTooltip('글 메뉴'), findsNothing);
    expect(find.text('댓글을 입력하세요'), findsNothing);
  });

  testWidgets('댓글: 그 글을 쓴 사람의 댓글에만 이름 뒤에 점', (tester) async {
    final long = '아주긴닉네임' * 5;
    final session = await _signedIn((req) async => _json(_article(comments: [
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
    final session = await _signedIn((req) async {
      if (req.method != 'GET') {
        sent.add('${req.method} ${req.url.path} ${req.body}');
        return req.method == 'POST' ? _json({'id': 9}, 201) : _json(null, 204);
      }
      return _json(_article(comments: [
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
    expect(find.byTooltip('답글'), findsOneWidget);
    expect(find.byTooltip('댓글 메뉴'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '새 댓글');
    await tester.tap(find.byTooltip('비밀 댓글로 쓰기'));
    await tester.pump();
    await tester.tap(find.byTooltip('댓글 올리기'));
    await tester.pumpAndSettle();
    expect(
        sent.last, contains('POST /api/v1/boards/free/articles/12/comments'));
    expect(jsonDecode(sent.last.split(' ').sublist(2).join(' ')),
        {'content': '새 댓글', 'secret': true});

    await tester.tap(find.byTooltip('답글'));
    await tester.pumpAndSettle();
    expect(find.text('남님에게 답글'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '답글입니다');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글 올리기'));
    await tester.pumpAndSettle();
    expect(sent.last, contains('"parentId":1'));

    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정'));
    await tester.pumpAndSettle();
    expect(find.text('댓글 수정'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '고친 댓글');
    await tester.pump();
    await tester.tap(find.byTooltip('댓글 저장'));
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
            ? _json(_board)
            : _json({'rows': [], 'page': 1, 'totalPages': 1});
    final guest = Session(
        ApiClient(baseUrl: 'http://server', client: MockClient(handler)));
    for (final session in [guest, await _signedIn(handler)]) {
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

  testWidgets('로그인: SNS 버튼이 위에, 브라우저에서 돌아오면 코드를 토큰으로 바꾼다', (tester) async {
    Map<String, dynamic>? exchanged;
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          if (req.url.path == '/api/v1/app') {
            return _json({
              'socialProviders': [
                {
                  'id': 'kakao',
                  'label': '카카오',
                  'startPath': '/app/social/kakao'
                }
              ],
              'signInCallback': 'javaboard://auth',
              'accountRecovery': true,
            });
          }
          exchanged = jsonDecode(req.body) as Map<String, dynamic>;
          return _json({'tokens': _tokens, 'member': _member});
        })));
    await session.loadAppInfo();
    final links = StreamController<Uri>();
    Uri? opened;
    await tester.pumpWidget(MaterialApp(
        home: LoginScreen(
            session: session,
            links: links.stream,
            openBrowser: (uri) async {
              opened = uri;
              return true;
            })));
    expect(
        tester.getTopLeft(find.text('카카오로 로그인')).dy <
            tester.getTopLeft(find.text('아이디')).dy,
        isTrue);
    expect(find.text('아이디 찾기'), findsOneWidget);
    expect(find.text('비밀번호 찾기'), findsOneWidget);

    await tester.tap(find.text('카카오로 로그인'));
    await tester.pump();
    expect(opened!.path, '/app/social/kakao');
    final challenge = opened!.queryParameters['challenge']!;
    expect(challenge.length, 43);

    links.add(Uri.parse('javaboard://auth?code=xyz'));
    await tester.pumpAndSettle();
    expect(exchanged!['code'], 'xyz');
    expect(exchanged!['verifier'], isNot(challenge));
    expect(session.signedIn, isTrue);
    unawaited(links.close());
  });

  testWidgets('비밀번호 찾기: 아이디와 이메일을 보내고 안내를 보여 준다', (tester) async {
    http.Request? sent;
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient((req) async {
          sent = req;
          return _json(null, 202);
        })));
    await tester.pumpWidget(
        MaterialApp(home: FindAccountScreen(session: session, password: true)));
    await tester.enterText(find.byType(TextField).first, 'me');
    await tester.enterText(find.byType(TextField).last, 'me@a.com');
    await tester.tap(find.text('메일 보내기'));
    await tester.pumpAndSettle();
    expect(sent!.url.path, '/api/v1/auth/find-password');
    expect(jsonDecode(sent!.body), {'username': 'me', 'email': 'me@a.com'});
    expect(find.text('로그인으로 돌아가기'), findsOneWidget);
  });

  testWidgets('알림: 목록을 보여 주고, 누르면 읽음으로 바꾸고 그 글을 연다', (tester) async {
    final asked = <String>[];
    final session = await _signedIn((req) async {
      asked.add('${req.method} ${req.url.path}');
      if (req.url.path == '/api/v1/notifications') {
        return _json({
          'items': [
            {
              'id': 5,
              'label': '댓글',
              'actor': '철수',
              'sentence': '님이 댓글을 남겼습니다',
              'post': '내 글 제목',
              'read': false,
              'createdAt': '12-20 10:00',
            }
          ],
          'nav': {'current': 1, 'total': 1},
          'total': 1,
          'unread': 1,
          'filter': 'all',
        });
      }
      if (req.url.path == '/api/v1/notifications/5/open') {
        return _json({
          'kind': 'ARTICLE',
          'link': '/boards/free/12#comment-3',
          'boardCode': 'free',
          'articleId': 12,
          'commentId': 3,
        });
      }
      if (req.url.path == '/api/v1/boards/free') return _json(_board);
      return _json(_article());
    });
    await tester
        .pumpWidget(MaterialApp(home: NotificationsScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('알림 (1)'), findsOneWidget);
    expect(find.text('철수 님이 댓글을 남겼습니다'), findsOneWidget);
    expect(find.text('내 글 제목'), findsOneWidget);
    await tester.tap(find.text('내 글 제목'));
    await tester.pumpAndSettle();
    expect(asked, contains('POST /api/v1/notifications/5/open'));
    expect(asked, contains('GET /api/v1/boards/free/articles/12'));
    expect(find.byType(ArticleScreen), findsOneWidget);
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
          client: MockClient((_) async => _json(info))));
      await session.loadAppInfo();
      await tester.pumpWidget(JavaboardApp(key: UniqueKey(), session: session));
      await tester.pump();
      expect(find.text(text), findsOneWidget);
      expect(find.text('javaboard'), findsNothing);
      expect(find.text('다시 확인'), findsOneWidget);
    }
  });
}
