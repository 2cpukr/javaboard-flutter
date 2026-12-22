import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';

http.Response json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// [answers]에 있는 "METHOD 경로"에는 그 값을([http.Response]면 그대로), 나머지는 [FakeServer]의 답을 주는 세션.
/// 읽은 주소는 [asked]에 "경로?쿼리"로, 바꾸는 요청은 [sent]에 "METHOD 경로 본문"으로 남깁니다.
Future<Session> sessionWith(Map<String, Object?> answers,
    {List<String>? asked, List<String>? sent, bool login = true}) async {
  final fake = FakeServer();
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      tokens: MemoryTokenStore(),
      client: MockClient((http.Request req) async {
        if (req.method == 'GET') {
          asked?.add('${req.url}'.replaceFirst('http://server', ''));
        } else if (!req.url.path.contains('/auth/')) {
          sent?.add('${req.method} ${req.url.path} ${req.body}');
        }
        final key = '${req.method} ${req.url.path}';
        if (!answers.containsKey(key)) return fake.handle(req);
        final answer = answers[key];
        return answer is http.Response ? answer : json(answer);
      })));
  await session.loadAppInfo();
  if (login) await session.login('me', 'pw');
  return session;
}

/// 주요 화면이 묻는 것에 답하는 가짜 서버. 받은 요청을 [asked]에 "METHOD 경로?쿼리"로 남깁니다.
/// [title]은 글 제목, [comments]는 글 하나의 댓글 수입니다.
class FakeServer {
  FakeServer({this.title = '글 제목', this.comments = 3});

  final String title;
  final int comments;
  final asked = <String>[];

  /// 주면 답을 이 일이 끝난 뒤에 보냅니다(느린 서버).
  Future<void> Function(http.Request req)? wait;

  static const boards = [
    {
      'groupName': '커뮤니티',
      'boards': [
        {'code': 'free', 'name': '자유게시판'},
        {'code': 'qna', 'name': '질문답변'},
      ]
    }
  ];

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
        'authorKey': 'key$id',
        'writtenAt': '12-21 10:00',
        'content': '댓글 내용 $id',
        'canReply': true,
        'byWriter': id == 1,
      };

  Future<http.Response> handle(http.Request req) async {
    asked.add('${req.method} ${req.url.path}'
        '${req.url.hasQuery ? '?${req.url.query}' : ''}');
    await wait?.call(req);
    final path = req.url.path;
    switch (path) {
      case '/api/v1/app':
        return json({'attendance': true, 'miniGames': true});
      case '/api/v1/auth/login':
        return json({
          'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
          'member': {'nickname': '나'}
        });
      case '/api/v1/auth/register':
        return json({
          'consents': [
            {
              'id': 'terms',
              'title': '이용약관',
              'required': true,
              'url': '/legal/terms'
            },
            {
              'id': 'collection',
              'title': '개인정보 수집·이용 동의',
              'required': true,
              'url': '/legal/collection'
            },
          ],
          'channels': [],
          'privacyUrl': '/legal/privacy',
        });
      case '/api/v1/home':
        final rows = [
          for (var i = 1; i <= 20; i++)
            {'boardCode': 'free', 'boardName': '자유게시판', 'article': _row(i)}
        ];
        return json({
          'recent': rows,
          'popular': rows.take(5).toList(),
          'groups': [],
        });
      case '/api/v1/boards':
        return json(boards);
      case '/api/v1/boards/free':
        return json({
          'board': {'secretMode': 'OPTIONAL', 'listScope': 'ALL'},
          'permissions': {'write': true, 'reply': true, 'comment': true},
          'postForm': true,
        });
      case '/api/v1/boards/free/articles':
        final page = int.parse(req.url.queryParameters['page'] ?? '1');
        return json({
          'rows': [
            if (req.url.queryParameters['q'] case final q?)
              {..._row(900), 'title': '찾은 글 $q'}
            else
              for (var i = 1; i <= 20; i++) _row((page - 1) * 20 + i)
          ],
          'page': page,
          'totalPages': req.url.queryParameters['q'] == null ? 5 : 1,
        });
      case '/api/v1/notifications/unread-count':
      case '/api/v1/messages/unread-count':
        return json({'unread': 2});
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
              }
          ],
          'page': 1,
          'totalPages': 1,
          'unread': 120,
          'notice': '쪽지는 2년이 지나면 자동으로 지워집니다. 남겨 둘 쪽지는 보관하세요.',
        });
      case '/api/v1/messages/compose':
        return json({
          'recipients': ['가나다라마바사아자차카타파하가나다라마바사아자차카타파하가나'],
          'title': 'Re: $title',
          'maxRecipients': 10,
          'dailyLimit': 100,
          'notice': '쪽지 내용은 암호화되어 저장되지 않습니다.',
          'recent': ['산들바람', '가나다라마바사아자차카타파하가나다라마바사아자차카타파하나나'],
          'quote': '\n\n----- 이전 쪽지 -----\n이전 내용',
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
        'comments': {
          'items': [for (var i = 1; i <= comments; i++) _comment(i)],
          'count': comments,
          'pages': {'current': 1, 'total': 1},
        },
      });
    }
    return json({'detail': '없음'}, 404);
  }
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
