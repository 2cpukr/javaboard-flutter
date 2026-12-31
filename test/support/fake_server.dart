import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/device_value.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/home/site_popups.dart';
import 'package:javaboard_app/javaboard_app.dart';

http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// [answers]에 있는 "METHOD 경로"에는 그 값을([http.Response]면 그대로, 함수면 요청을 넣어 부른 답을,
/// [Future]면 그때까지 늦게), 나머지는 [server]의 답을 주는 세션.
/// 읽은 주소는 [asked]에 "경로?쿼리"로, 바꾸는 요청은 [sent]에 "METHOD 경로 본문"으로 남깁니다.
Future<Session> sessionWith(Map<String, Object?> answers,
    {List<String>? asked,
    List<String>? sent,
    bool login = true,
    FakeServer? server}) async {
  final fake = server ?? FakeServer();
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      tokens: MemoryTokenStore(),
      client: MockClient((http.Request req) async {
        if (req.method == 'GET') {
          asked?.add('${req.url}'.replaceFirst('http://server', ''));
        } else if (!req.url.path.contains('/auth/')) {
          // 사진이 든 요청은 글자가 아닌 바이트도 있습니다.
          sent?.add('${req.method} ${req.url.path} '
              '${utf8.decode(req.bodyBytes, allowMalformed: true)}');
        }
        final key = '${req.method} ${req.url.path}';
        if (!answers.containsKey(key)) return fake.handle(req);
        var answer = answers[key];
        if (answer is Object? Function(http.Request)) answer = answer(req);
        if (answer is Future) answer = await answer;
        return answer is http.Response ? answer : json(answer);
      })));
  await session.loadAppInfo();
  if (login) await session.login('me', 'pw');
  return session;
}

/// 로그인한 세션. 로그인 말고는 모두 [handler]가 답합니다.
Future<Session> signedIn(
    Future<http.Response> Function(http.Request) handler) async {
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async => req.url.path == '/api/v1/auth/login'
          ? json({
              'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
              'member': {'nickname': '나'}
            })
          : handler(req))));
  await session.login('me', 'pw');
  return session;
}

/// 앱 정보([info])까지 받은 세션. 요청은 "METHOD 경로?쿼리 본문"으로 [log]에 남깁니다.
/// [login]이면 로그인한 상태.
Future<Session> loggedSession(
    List<String> log, Future<http.Response> Function(http.Request) handler,
    {Map<String, dynamic> info = const {}, bool login = true}) async {
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async {
        if (req.url.path == '/api/v1/auth/login') {
          return json({
            'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
            'member': {'nickname': '나'}
          });
        }
        if (req.url.path == '/api/v1/app') return json(info);
        log.add('${req.method} ${req.url.path}'
            '${req.url.hasQuery ? '?${req.url.query}' : ''}'
            '${req.body.isEmpty ? '' : ' ${req.body}'}');
        return handler(req);
      })));
  await session.loadAppInfo();
  if (login) await session.login('me', 'pw');
  return session;
}

/// 기기 저장소 대신 메모리에만 두는 값.
class MemoryValue implements DeviceValue {
  MemoryValue([this.value]);

  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String value) async => this.value = value;
}

class MemoryHiddenPopups implements HiddenPopups {
  final values = <String, int>{};

  @override
  Future<int?> until(String key) async => values[key];

  @override
  Future<void> hide(String key, int until) async => values[key] = until;
}

/// 목록의 글 제목. 뒤에 댓글 수가 붙거나 줄이 띄어쓰기에서만 바뀌게 한 제목도 찾습니다.
Finder findTitle(String title) => find.byWidgetPredicate(
    (widget) => widget is Text && shownTitle(widget) == title,
    description: 'title "$title"');

/// 글자만(보이지 않는 글자와 댓글 수 자리를 뺀 것).
String shownTitle(Text text) =>
    (text.data ?? text.textSpan!.toPlainText(includeSemanticsLabels: false))
        .replaceAll(RegExp('[\u2060\uFFFC]'), '');

/// 주요 화면이 묻는 것에 답하는 가짜 서버. 받은 요청을 [asked]에 "METHOD 경로?쿼리"로 남깁니다.
/// [title]은 글 제목, [comments]는 글 하나의 댓글 수이고 한 쪽에 [commentsPerPage]개씩 줍니다. 게시판에는
/// 공지가 하나 있습니다.
class FakeServer {
  FakeServer(
      {this.title = '글 제목', this.comments = 3, this.commentsPerPage = 1000});

  /// 가장 긴 닉네임(30자).
  static const longNickname = '가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나';

  final String title;
  int comments;

  /// 비밀 댓글의 번호(이 회원에게는 보임).
  final secretComments = <int>{};
  final int commentsPerPage;

  /// 앱이 쓴 댓글의 번호(내 댓글).
  final _mine = <int>{};
  final asked = <String>[];

  /// 주면 답을 이 일이 끝난 뒤에 보냅니다(느린 서버).
  Future<void> Function(http.Request req)? wait;

  /// 별로 고른 내 게시판.
  static const myBoards = [
    {'code': 'free', 'name': '자유게시판'},
    {'code': 'hw', 'name': '서버와 네트워크 장비 이야기 게시판'},
  ];

  /// 내 게시판과 거기에 켜고 끌 수 있는 모든 것.
  static const myMenu = {
    'most': 20,
    'picked': [
      {'key': '1', 'name': '자유게시판', 'board': 'free'},
      {'key': '2', 'name': '서버와 네트워크 장비 이야기 게시판', 'board': 'hw'},
    ],
    'groups': [
      {
        'name': '바로가기',
        'items': [
          {'key': 'attendance', 'name': '출석체크', 'board': null},
          {'key': 'ranking', 'name': '회원순위', 'board': null},
          {'key': 'next-year', 'name': '앱이 모르는 것', 'board': null},
        ]
      },
      {
        'name': '커뮤니티',
        'items': [
          {'key': '1', 'name': '자유게시판', 'board': 'free'},
          {'key': '2', 'name': '서버와 네트워크 장비 이야기 게시판', 'board': 'hw'},
          {'key': '3', 'name': 'QnA', 'board': 'qna'},
        ]
      },
    ]
  };

  static const boards = [
    {
      'groupName': '커뮤니티',
      'boards': [
        {'code': 'free', 'name': '자유게시판'},
        {'code': 'qna', 'name': '질문답변'},
      ]
    }
  ];

  /// 앱 설정(GET /api/v1/app) 가운데 로그인에 쓰는 것.
  static final signIn = {
    'socialProviders': [
      for (final (id, label) in const [
        ('naver', '네이버'),
        ('kakao', '카카오'),
        ('google', '구글'),
        ('apple', '애플'),
      ])
        {'id': id, 'label': label, 'startPath': '/app/social/$id'}
    ],
    'signInCallback': 'javaboard://auth',
    'accountRecovery': true,
  };

  /// 가입 화면(GET /api/v1/auth/register). 규칙은 진짜 서버의 것 가운데 하나씩입니다.
  static final signupForm = {
    'hints': {
      'username': '영문 소문자·숫자·점·밑줄·하이픈, 4~50자',
      'password': '8~72자, 영문·숫자·특수문자 포함',
      'nickname': '2~30자',
    },
    'rules': {
      'username': [
        {
          'pattern': r'^[A-Za-z0-9._-]*$',
          'message': '아이디는 영문·숫자·점·밑줄·하이픈만 됩니다.'
        },
        {'pattern': r'^.{4,50}$', 'message': '아이디는 4~50자여야 합니다.'},
      ],
      'password': [
        for (final (pattern, missing) in [
          (r'^.{8,}$', '8자 이상'),
          ('[A-Za-z]', '영문'),
          ('[0-9]', '숫자'),
          ('[^A-Za-z0-9]', '특수문자'),
        ])
          {'pattern': pattern, 'message': '비밀번호에 더 필요한 것: ', 'missing': missing}
      ],
      'nickname': [
        {'pattern': r'^.{2,30}$', 'message': '닉네임은 2~30자여야 합니다.'},
      ],
      'email': [
        {'pattern': r'^[^\s@]+@[^\s@]+$', 'message': '올바른 이메일 형식이 아닙니다.'},
      ],
    },
    'consents': [
      {'id': 'terms', 'title': '이용약관', 'required': true, 'url': '/legal/terms'},
      {
        'id': 'collection',
        'title': '개인정보 수집·이용 동의',
        'required': true,
        'url': '/legal/collection'
      },
      {
        'id': 'marketing',
        'title': '마케팅 정보 수신 동의',
        'required': false,
        'url': '/legal/marketing'
      },
    ],
    'channels': [
      {'id': 'notification', 'label': '알림', 'chosen': false},
      {'id': 'message', 'label': '쪽지', 'chosen': false},
    ],
    'privacyUrl': '/legal/privacy',
  };

  /// 로그인한(또는 [login]이 false면 방문자) 세션.
  Future<Session> session({bool login = true}) async {
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        client: MockClient(handle),
        tokens: MemoryTokenStore()));
    await session.loadAppInfo();
    if (login) await session.login('me', 'pw');
    asked.clear();
    return session;
  }

  Map<String, dynamic> _homeRow(int id) =>
      {'boardCode': 'free', 'boardName': '자유게시판', 'article': _row(id)};

  Map<String, dynamic> _row(int id) => {
        'id': id,
        'title': '$title $id',
        'author': '글쓴이$id',
        'authorKey': 'key$id',
        'date': '12-21',
        'views': 1234,
        'comments': 12,
        'recommends': 3,
      };

  Map<String, dynamic> _comment(int id) => {
        'id': id,
        'author': '회원$id',
        'edited': true,
        'authorKey': 'key$id',
        'writtenAt': '2026-12-21 10:00',
        'content': '댓글 내용 $id',
        'canReply': true,
        'byWriter': id == 1,
        'secret': secretComments.contains(id),
        'mine': _mine.contains(id),
      };

  Map<String, dynamic> _commentPage(int page) => {
        'items': [
          for (var i = (page - 1) * commentsPerPage + 1;
              i <= min(comments, page * commentsPerPage);
              i++)
            _comment(i)
        ],
        'count': comments,
        'pages': {
          'current': page,
          'total': max(1, (comments / commentsPerPage).ceil()),
        },
      };

  Map<String, dynamic> _pageOf(List<Map<String, dynamic>> rows) => {
        'rows': rows,
        'total': rows.length,
        'page': 1,
        'totalPages': 1,
      };

  Future<http.Response> handle(http.Request req) async {
    asked.add('${req.method} ${req.url.path}'
        '${req.url.hasQuery ? '?${req.url.query}' : ''}');
    await wait?.call(req);
    final path = req.url.path;
    switch (path) {
      case '/api/v1/app':
        return json({
          'attendance': true,
          'miniGames': true,
          'memberBlocks': true,
          ...signIn,
        });
      case '/api/v1/auth/login':
        return json({
          'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
          'member': {'nickname': '나'}
        });
      case '/api/v1/auth/register':
        return json(signupForm);
      case '/api/v1/home':
        return json({
          'recent': [for (var i = 1; i <= 10; i++) _homeRow(i)],
          'popular': [for (var i = 1; i <= 5; i++) _homeRow(i)],
        });
      case '/api/v1/recent':
        final page = int.parse(req.url.queryParameters['page']!);
        return json({
          'rows': [for (var i = 1; i <= 20; i++) _homeRow((page - 1) * 20 + i)],
          'page': page,
          'totalPages': 3,
        });
      case '/api/v1/boards':
        return json(boards);
      case '/api/v1/boards/free':
        return json({
          'board': {
            'name': '자유게시판',
            'secretMode': 'OPTIONAL',
            'listScope': 'ALL'
          },
          'permissions': {'write': true, 'reply': true, 'comment': true},
          'postForm': true,
        });
      case '/api/v1/boards/free/articles':
        final page = int.parse(req.url.queryParameters['page'] ?? '1');
        return json({
          'notices': [
            if (page == 1 && !req.url.queryParameters.containsKey('q'))
              {..._row(900), 'title': '공지 $title'}
          ],
          'rows': [
            if (req.url.queryParameters['q'] case final q?)
              {..._row(901), 'title': '찾은 글 $q'}
            else
              for (var i = 1; i <= 20; i++) _row((page - 1) * 20 + i)
          ],
          'page': page,
          'totalPages': req.url.queryParameters['q'] == null ? 5 : 1,
        });
      case '/api/v1/me/unread':
        return json({'notifications': 2, 'messages': 2});
      case '/api/v1/messages':
        return json({
          'rows': [
            for (var i = 1; i <= 5; i++)
              {
                'id': i,
                'counterpart': '아주아주긴닉네임회원$i',
                'title': '$title $i',
                'sentAt': '12-21 10:00',
                'readAt': null,
                'received': true,
                'kept': i == 1,
                'photos': i.isEven,
              }
          ],
          'page': 1,
          'totalPages': 1,
          'unread': 120,
          'notice': '쪽지는 2년이 지나면 자동으로 지워집니다. 남겨 둘 쪽지는 보관하세요.',
        });
      case '/api/v1/messages/1':
        return json({
          'id': 1,
          'box': 'inbox',
          'counterpart': longNickname,
          'counterpartNickname': longNickname,
          'title': title,
          'content': '쪽지 내용입니다. ' * 20,
          'sentAt': '2026-12-21 10:00:12',
          'kept': true,
          'canAnswer': true,
          'reportable': true,
          'blockable': true,
        });
      case '/api/v1/messages/recipients/check':
        return json({
          'nickname': req.url.queryParameters['nickname'],
          'available': true,
        });
      case '/api/v1/messages/compose':
        // 진짜 서버처럼 받는 사람은 to나 toKey, 답장 제목과 이전 내용은 reply를 줬을 때만 넣습니다.
        final to = req.url.queryParameters['to'];
        final answer = req.url.queryParameters.containsKey('reply');
        return json({
          'recipients': [
            if (to != null)
              to
            else if (req.url.queryParameters.containsKey('toKey'))
              longNickname,
          ],
          'title': answer ? 'Re: $title' : '',
          'maxRecipients': 10,
          'dailyLimit': 100,
          'photoMax': 3,
          'photoMaxBytes': 10 * 1024 * 1024,
          'notice': '쪽지 내용은 암호화되어 저장되지 않습니다.',
          'recent': answer ? [] : ['산들바람', '$longNickname나'],
          'quote': answer ? '\n\n----- 이전 쪽지 -----\n이전 내용' : '',
        });
      case '/api/v1/messages/blocks':
        return json([
          {'key': 'key1', 'name': longNickname, 'since': '2026-12-20'}
        ]);
      case '/api/v1/messages/blocks/allowed':
        return json({
          'enabled': true,
          'allowed': true,
          'cost': 1000,
          'rules': ['한 명을 차단할 때 포인트 1,000점이 빠집니다.'],
        });
      case '/api/v1/notifications':
        return json({
          'items': [
            {
              'id': 1,
              'type': 'COMMENT',
              'label': '댓글',
              'actor': longNickname,
              'sentence': '님이 내 글에 댓글을 남겼습니다.',
              'post': title,
              'summary': '댓글 내용',
              'read': false,
              'createdAt': '12-21 10:00',
            },
            {
              'id': 2,
              'type': 'AI_APP',
              'label': 'AI 앱',
              'actor': '새 AI 앱',
              'sentence': '이 내 계정에 연결되었습니다. 내가 한 일이 아니면 마이페이지에서 '
                  '연결을 끊고 비밀번호를 바꾸세요.',
              'summary': 'Claude',
              'read': true,
              'createdAt': '12-20 10:00',
            },
          ],
          'nav': {'current': 1, 'total': 1},
          'unread': 1,
        });
      case '/api/v1/me/boards':
        return json(myBoards);
      case '/api/v1/me/menu':
        return json(myMenu);
      case '/api/v1/me/profile':
        return json({
          'profile': {'nickname': longNickname},
          'consents': [
            {
              'document': {'id': 'marketing', 'title': '소식 받기'},
              'agreed': false,
            }
          ],
        });
      case '/api/v1/me/bio':
        return json({'content': '소개', 'open': true, 'maxLength': 200});
      case '/api/v1/me/icon':
        return json(
            {'iconUrl': null, 'height': 20, 'maxWidth': 80, 'maxKb': 50});
      case '/api/v1/me/ai':
        return json({'hidden': false, 'apps': false});
      case '/api/v1/me/sign-ins':
        return json(_pageOf([
          for (final success in [true, false])
            {
              'time': '2026-12-21 10:00:27',
              'success': success,
              'method': '아이디',
              'result': success ? '성공' : '비밀번호 틀림',
              'ipAddress': '1.2.3.4',
              'browser': 'Chrome · Android',
            }
        ]));
      case '/api/v1/games/vote':
        return json({
          'today': {
            'id': 3,
            'term': '12월 30일 ~ 1월 5일',
            'a': title.substring(0, min(15, title.length)),
            'b': '랙마운트 서버 열다섯 글자',
            'done': true,
            'mine': 'A',
            'total': 1234,
            'percentA': 62,
            'percentB': 38,
            'author': longNickname,
            'candidateId': 9,
          },
          'candidates': [
            for (var i = 1; i <= 3; i++)
              {
                'id': i,
                'rank': i,
                'a': title.substring(0, min(15, title.length)),
                'b': '랙마운트 서버 열다섯 글자',
                'recommends': 1234,
                'author': longNickname,
                'mine': i == 2,
                'editable': i == 2,
                'next': i == 1,
              }
          ],
          'past': [
            {'day': '12-23', 'a': '공랭', 'b': '수랭', 'winner': 'A', 'percent': 62}
          ],
          'morePast': true,
          'rules': ['추천이 가장 많은 vs가 다음에 걸립니다.'],
          'page': 1,
          'pages': 2,
        });
      case '/api/v1/me/articles':
      case '/api/v1/me/comments':
      case '/api/v1/me/scraps':
        return json(_pageOf([
          {
            'boardCode': 'free',
            'boardName': '자유게시판',
            'articleId': 7,
            'title': title,
            'date': '12-21',
            'comments': 3,
            if (path.endsWith('comments')) ...{'commentId': 3, 'text': '댓글 내용'},
            if (path.endsWith('scraps')) 'scrapId': 1,
          }
        ]));
      case '/api/v1/rankings':
        return json({
          'from': '2026-12-14',
          'to': '2026-12-20',
          'boards': [
            for (final (label, unit) in [
              ('포인트', '점'),
              ('게시글', '개'),
              ('댓글', '개')
            ])
              {
                'label': label,
                'unit': unit,
                'places': [
                  for (final (i, name) in [longNickname, '나', '영희'].indexed)
                    {
                      'rank': i + 1,
                      'name': name,
                      'key': 'key$i',
                      'score': 12000 - i,
                    }
                ],
              }
          ],
        });
      case '/api/v1/popups':
        return json({'popups': []});
      case '/api/v1/banners':
        return json({'banners': []});
    }
    if (RegExp(r'^/api/v1/boards/free/articles/\d+$').hasMatch(path)) {
      return json({
        'article': {
          ..._row(int.parse(path.split('/').last)),
          'content': '본문입니다. ' * 20,
          'writtenAt': '2026-12-21 10:00',
          'mine': true,
          'canReply': true,
        },
        'permissions': {'comment': true, 'reply': true},
        'scrapped': false,
        'votes': {
          'recommend': true,
          'disrecommend': true,
          'recommends': 3,
          'disrecommends': 1,
          'mine': null,
          'canVote': false,
        },
        'comments': _commentPage(1),
      });
    }
    if (RegExp(r'^/api/v1/boards/free/articles/\d+/comments$').hasMatch(path)) {
      if (req.method == 'POST') {
        _mine.add(++comments);
        return json({'id': comments}, 201);
      }
      return json(
          _commentPage(int.parse(req.url.queryParameters['page'] ?? '1')));
    }
    return json({'detail': '없음'}, 404);
  }
}

/// 바깥 브라우저로 연 주소를 모읍니다(실제로 열지 않음).
List<String> openedLinks(WidgetTester tester) {
  final urls = <String>[];
  const channel = MethodChannel('plugins.flutter.io/url_launcher');
  tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel,
      (call) async {
    if (call.method == 'launch') urls.add('${(call.arguments as Map)['url']}');
    return true;
  });
  addTearDown(() => tester.binding.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, null));
  return urls;
}

/// 바깥 브라우저 대신: 앱이 연 주소를 [opened]에 모으고, [back]으로 앱 주소를 열어 돌아옵니다.
class FakeBrowser {
  final opened = <Uri>[];
  final _links = StreamController<Uri>.broadcast();

  Stream<Uri> get links => _links.stream;

  Future<bool> open(Uri uri) async {
    opened.add(uri);
    return true;
  }

  /// 브라우저가 javaboard://auth?[result]를 엽니다(예: code=abc).
  Future<void> back(WidgetTester tester, String result) async {
    _links.add(Uri.parse('javaboard://auth?$result'));
    await tester.pumpAndSettle();
  }
}

/// 다른 앱으로 갔다가([leaveApp]) 돌아옵니다([comeBack]).
Future<void> leaveApp(WidgetTester tester) => goThrough(tester, const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]);

Future<void> comeBack(WidgetTester tester) => goThrough(tester, const [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]);

Future<void> goThrough(
    WidgetTester tester, List<AppLifecycleState> states) async {
  states.forEach(tester.binding.handleAppLifecycleStateChanged);
  await tester.pumpAndSettle();
}

/// 화면 크기([size], 논리 픽셀)와 글자 크기 배율([textScale])을 정합니다.
void phone(WidgetTester tester,
    {Size size = const Size(390, 844), double textScale = 1}) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = size;
  tester.platformDispatcher.textScaleFactorTestValue = textScale;
  addTearDown(tester.view.reset);
  addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
}

/// 화면 하나를 앱 기본 테마로 띄우고 서버 답이 올 때까지 기다립니다.
Future<void> show(WidgetTester tester, Widget screen) async {
  await tester.pumpWidget(
      MaterialApp(theme: const JavaboardConfig().themeOrDefault, home: screen));
  await tester.pumpAndSettle();
}

/// 안드로이드 기본 글꼴(Roboto, Flutter에 들어 있음)로 그립니다. 테스트 기본 글꼴은 모든 글자가
/// 정사각형이라 숫자·영문 폭이 실제의 두 배쯤 되어, 넘침을 잴 때는 이 글꼴이 필요합니다.
Future<void> loadPhoneFont() async {
  final fonts = '${Platform.environment['FLUTTER_ROOT']}'
      '/bin/cache/artifacts/material_fonts';
  final loader = FontLoader('Roboto');
  for (final weight in ['Regular', 'Medium', 'Bold']) {
    final bytes = File('$fonts/Roboto-$weight.ttf').readAsBytesSync();
    loader.addFont(Future.value(ByteData.sublistView(bytes)));
  }
  await loader.load();
}
