import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/attendance_screen.dart';
import 'package:javaboard_app/widgets/favorite_boards.dart';
import 'package:javaboard_app/screens/my_reports_screen.dart';
import 'package:javaboard_app/screens/search_screen.dart';

http.Response _json(Object? body, [int status = 200]) => http.Response.bytes(
      body == null ? const [] : utf8.encode(jsonEncode(body)),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

/// 요청을 "METHOD 경로?쿼리 본문"으로 [log]에 남기는 세션. [login]이면 로그인한 상태.
Future<Session> _session(
    List<String> log, Future<http.Response> Function(http.Request) handler,
    {Map<String, dynamic> info = const {}, bool login = true}) async {
  final session = Session(ApiClient(
      baseUrl: 'http://server',
      client: MockClient((req) async {
        if (req.url.path == '/api/v1/auth/login') {
          return _json({
            'tokens': {'accessToken': 'a', 'refreshToken': 'r'},
            'member': {'nickname': '나'}
          });
        }
        if (req.url.path == '/api/v1/app') return _json(info);
        log.add('${req.method} ${req.url.path}'
            '${req.url.hasQuery ? '?${req.url.query}' : ''}'
            '${req.body.isEmpty ? '' : ' ${req.body}'}');
        return handler(req);
      })));
  await session.loadAppInfo();
  if (login) await session.login('me', 'pw');
  return session;
}

void _tall(WidgetTester tester) {
  tester.view.physicalSize = const Size(800, 4000);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Map<String, dynamic> _attendance(
        {String key = 'greeting', bool attended = false}) =>
    {
      'open': true,
      'pointsOn': true,
      'game': {
        'key': key,
        'label': key == 'rps' ? '가위바위보' : '덕담',
        'rules': ['하루 한 번 출석합니다.'],
        'form': key == 'rps'
            ? {
                'phrases': ['좋은 하루'],
                'maxLength': 20
              }
            : {'greetingLength': 20},
      },
      'attend': {
        'canAttend': !attended,
        'result': attended ? {'points': 37, 'deleted': false} : null
      },
      'today': {'members': attended ? 2 : 1, 'summary': null},
      'calendar': {
        'title': '2026년 12월',
        'previous': '2026-11',
        'next': null,
        'weeks': [
          [
            for (var d = 20; d <= 26; d++)
              {
                'day': d,
                'attended': d == 20,
                'today': d == 21,
                'date': '2026-12-$d'
              }
          ]
        ],
      },
      'listDay': '12월 21일',
      'listDate': '2026-12-21',
      'greetings': [
        {
          'id': 1,
          'nickname': '먼저온이',
          'greeting': '좋은 아침',
          'points': 107,
          'note': '5일 연속',
          'arrivalRank': 1,
          'time': '00:00',
          'mine': false
        },
        if (attended)
          {
            'id': 2,
            'nickname': '나',
            'greeting': '반갑습니다',
            'points': 37,
            'note': '8일 연속',
            'arrivalRank': 2,
            'time': '07:15',
            'mine': true
          },
      ],
      'total': attended ? 2 : 1,
      'page': 1,
      'totalPages': 1,
      'ranking': {
        'title': '이번 주 명예의 전당',
        'rows': [
          {'rank': 1, 'nickname': '먼저온이', 'points': 412, 'days': 7, 'run': null}
        ],
        'note': '이번 주 출석 포인트 합계 순서입니다.'
      },
    };

class _MemoryFavorites implements FavoriteStore {
  String? value;

  @override
  Future<String?> read() async => value;

  @override
  Future<void> write(String v) async => value = v;
}

Map<String, dynamic> _homeRow(int id, String title) => {
      'boardCode': 'hw',
      'boardName': '하드웨어',
      'article': {
        'id': id,
        'title': title,
        'author': '글쓴이',
        'date': '07:12',
        'comments': 3
      }
    };

/// 첫 화면·게시판 탭이 묻는 것: 첫 화면 글, 게시판 목록, 하드웨어 게시판 글 목록.
Future<http.Response> _homeServer(http.Request req) async {
  switch (req.url.path) {
    case '/api/v1/home':
      return _json({
        'recent': [for (var i = 1; i <= 6; i++) _homeRow(i, '최근 글 $i')],
        'popular': [_homeRow(9, '인기 있는 글')],
        'groups': [
          {
            'groupName': '커뮤니티',
            'boards': [
              {
                'code': 'hw',
                'name': '하드웨어',
                'articles': [
                  {
                    'id': 5,
                    'title': '상자 글',
                    'author': '글쓴이',
                    'date': '어제',
                    'comments': 2
                  }
                ]
              }
            ]
          }
        ]
      });
    case '/api/v1/boards':
      return _json([
        {
          'groupName': '커뮤니티',
          'boards': [
            {'code': 'hw', 'name': '하드웨어'},
            {'code': 'free', 'name': '자유게시판'}
          ]
        }
      ]);
    case '/api/v1/boards/hw/articles':
      return _json({
        'rows': [
          {'id': 7, 'title': '즐겨찾기 글 7', 'author': '가', 'date': '어제'},
          {'id': 8, 'title': '즐겨찾기 글 8', 'author': '나', 'date': '07:00'}
        ],
        'page': 1,
        'totalPages': 1
      });
    case '/api/v1/notifications/unread-count':
    case '/api/v1/messages/unread-count':
      return _json({'unread': 0});
  }
  return _json({'detail': '없음'}, 404);
}

void main() {
  testWidgets('첫 화면: 바로가기 아이콘, 인기·최근 탭, 글을 누르면 그 게시판 글이 열린다', (tester) async {
    _tall(tester);
    final log = <String>[];
    final session = await _session(log, _homeServer,
        info: {'attendance': true, 'miniGames': false});
    await tester.pumpWidget(JavaboardApp(session: session));
    await tester.pumpAndSettle();

    expect(find.byTooltip('출석체크'), findsOneWidget);
    expect(find.byTooltip('미니 게임'), findsNothing);
    expect(find.byTooltip('회원 순위'), findsOneWidget);
    expect(find.text('인기 있는 글'), findsOneWidget);
    expect(find.text('최근 글 6'), findsNothing);
    await tester.tap(find.text('최근'));
    await tester.pumpAndSettle();
    expect(find.text('최근 글 6'), findsOneWidget);
    expect(find.text('하드웨어  글쓴이  07:12'), findsWidgets);

    await tester.tap(find.text('최근 글 6'));
    await tester.pumpAndSettle();
    expect(log, contains('GET /api/v1/boards/hw/articles/6'));
  });

  testWidgets('게시판 탭: 앱 설정 게시판은 최근 글 상자, 목록에서 별을 누르면 내 게시판 탭에 모인다',
      (tester) async {
    _tall(tester);
    final store = _MemoryFavorites();
    FavoriteBoards.store = store;
    final log = <String>[];
    final session = await _session(log, _homeServer);
    await tester.pumpWidget(JavaboardApp(session: session));
    await tester.pumpAndSettle();

    await tester.tap(find.text('내 게시판'));
    await tester.pumpAndSettle();
    expect(find.textContaining('☆을 누른 게시판'), findsOneWidget);

    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    expect(find.text('상자 글'), findsOneWidget);
    expect(find.text('자유게시판'), findsOneWidget);
    expect(find.byTooltip('내 게시판에 넣기'), findsNothing);
    // 별은 게시판 목록 화면 위에서 누릅니다.
    await tester.tap(find.text('하드웨어'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('내 게시판에 넣기'));
    await tester.pumpAndSettle();
    expect(store.value, contains('"code":"hw"'));
    expect(find.byTooltip('내 게시판에서 빼기'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('홈'));
    await tester.pumpAndSettle();
    expect(log, contains('GET /api/v1/boards/hw/articles'));
    expect(find.text('즐겨찾기 글 8'), findsOneWidget);
    expect(find.text('즐겨찾기 글 7'), findsOneWidget);
    // 새 글(번호가 큰 글)이 위에.
    expect(tester.getTopLeft(find.text('즐겨찾기 글 8')).dy,
        lessThan(tester.getTopLeft(find.text('즐겨찾기 글 7')).dy));
  });

  testWidgets('로그인하지 않으면 알림·쪽지·내 정보 탭은 로그인 안내', (tester) async {
    final log = <String>[];
    final session = await _session(log, _homeServer, login: false);
    await tester.pumpWidget(JavaboardApp(session: session));
    await tester.pumpAndSettle();
    expect(find.byTooltip('글쓰기'), findsNothing);
    await tester.tap(find.byTooltip('쪽지'));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 쪽지를 볼 수 있어요.'), findsOneWidget);
    expect(log.where((l) => l.contains('/messages')), isEmpty);
  });

  testWidgets('통합 검색: 인기 검색어로 찾고, 찾은 낱말을 칠하고, 게시판·순서를 바꾼다', (tester) async {
    final log = <String>[];
    final session = await _session(log, (req) async {
      if (req.url.path == '/api/v1/search/popular') {
        return _json({
          'keywords': ['메인보드']
        });
      }
      final short = req.url.queryParameters['q'] == '짧';
      return _json({
        'q': req.url.queryParameters['q'],
        'refusal': short ? '검색어는 낱말마다 3글자 이상 입력하세요.' : null,
        'total': short ? 0 : 2,
        'capped': false,
        'page': 1,
        'totalPages': 1,
        'tabs': short
            ? []
            : [
                {'boardId': 1, 'name': '자유', 'count': 1, 'capped': false},
                {'boardId': 2, 'name': '하드웨어', 'count': 1, 'capped': false},
              ],
        'results': short
            ? []
            : [
                {
                  'id': 32,
                  'boardCode': 'hw',
                  'boardName': '하드웨어',
                  'title': [
                    {'text': '중고 ', 'match': false},
                    {'text': '메인보드', 'match': true}
                  ],
                  'snippet': [],
                  'author': '보드매니아',
                  'date': '12-19',
                  'inComments': true
                }
              ],
      });
    }, login: false);
    await tester.pumpWidget(MaterialApp(home: SearchScreen(session: session)));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ActionChip, '메인보드'));
    await tester.pumpAndSettle();
    expect(log.last, startsWith('GET /api/v1/search?q='));
    expect(log.last, contains('sort=RELEVANCE&page=1'));
    expect(find.text('결과 2개'), findsOneWidget);
    expect(find.textContaining('댓글에서 찾음'), findsOneWidget);
    final title = tester.widget<Text>(find.byWidgetPredicate(
        (w) => w is Text && w.textSpan?.toPlainText() == '중고 메인보드'));
    final spans = (title.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(spans.last.style?.fontWeight, FontWeight.bold);

    await tester.tap(find.text('하드웨어 1'));
    await tester.pumpAndSettle();
    expect(log.last, endsWith('&board=2'));
    await tester.tap(find.text('최신'));
    await tester.pumpAndSettle();
    expect(log.last, contains('sort=RECENT'));

    await tester.enterText(find.byType(TextField), '짧');
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('검색어는 낱말마다 3글자 이상 입력하세요.'), findsOneWidget);
  });

  testWidgets('출석체크: 덕담을 쓰고 출석하면 결과를 보이고, 내 덕담을 지운다', (tester) async {
    _tall(tester);
    final log = <String>[];
    var attended = false;
    final session = await _session(log, (req) async {
      if (req.method == 'POST') attended = true;
      if (req.method == 'DELETE') return _json(null, 204);
      return _json(_attendance(attended: attended));
    });
    await tester
        .pumpWidget(MaterialApp(home: AttendanceScreen(session: session)));
    await tester.pumpAndSettle();

    expect(find.text('오늘 1명 출석'), findsOneWidget);
    expect(find.text('12월 21일 출석 1명'), findsOneWidget);
    expect(find.text('412점 · 7일'), findsOneWidget);
    // 덕담을 쓰기 전에 글자 한도가 보입니다.
    expect(find.text('0/20'), findsOneWidget);
    await tester.enterText(find.byType(TextField), ' 반갑습니다 ');
    await tester.tap(find.text('출석하기'));
    await tester.pumpAndSettle();
    expect(log,
        contains(startsWith('POST /api/v1/attendance {"greeting":"반갑습니다"')));
    expect(find.text('오늘 출석했습니다'), findsOneWidget);
    expect(find.text('+37점'), findsOneWidget);
    expect(find.text('출석하기'), findsNothing);

    await tester.tap(find.text('20'));
    await tester.pumpAndSettle();
    expect(log.last, 'GET /api/v1/attendance?date=2026-12-20&page=1');

    await tester.tap(find.byTooltip('내 덕담 지우기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(log, contains('DELETE /api/v1/attendance/2'));
  });

  testWidgets('출석체크: 가위바위보는 손을 골라야 출석하고, 모르는 방식과 비회원은 안내만', (tester) async {
    _tall(tester);
    final log = <String>[];
    var key = 'rps';
    final session = await _session(log, (req) async {
      if (req.method == 'POST') {
        return _json({'detail': '문구를 2자 이상 입력하세요.'}, 400);
      }
      return _json(_attendance(key: key));
    });
    await tester
        .pumpWidget(MaterialApp(home: AttendanceScreen(session: session)));
    await tester.pumpAndSettle();
    FilledButton button() =>
        tester.widget(find.widgetWithText(FilledButton, '출석하기'));
    expect(button().onPressed, isNull);
    await tester.tap(find.text('✌️ 가위'));
    await tester.tap(find.text('좋은 하루'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('출석하기'));
    await tester.pumpAndSettle();
    expect(log.last,
        'POST /api/v1/attendance {"greeting":"좋은 하루","choice":"SCISSORS"}');
    expect(find.text('문구를 2자 이상 입력하세요.'), findsOneWidget);

    key = 'coin';
    await tester.pumpWidget(MaterialApp(
        home: AttendanceScreen(key: UniqueKey(), session: session)));
    await tester.pumpAndSettle();
    expect(find.text('웹에서 출석하기'), findsOneWidget);
    expect(find.text('출석하기'), findsNothing);

    final guest = await _session(
        [], (req) async => _json({..._attendance(), 'attend': null}),
        login: false);
    await tester.pumpWidget(
        MaterialApp(home: AttendanceScreen(key: UniqueKey(), session: guest)));
    await tester.pumpAndSettle();
    expect(find.text('로그인하면 출석할 수 있습니다.'), findsOneWidget);
  });

  testWidgets('내 신고: 처리 상태를 보이고, 누르면 신고한 글이 열린다', (tester) async {
    final log = <String>[];
    final session = await _session(log, (req) async {
      if (req.url.path == '/api/v1/me/reports') {
        return _json({
          'rows': [
            {
              'kind': '댓글',
              'summary': '광고 댓글',
              'reason': '광고·홍보',
              'status': '접수',
              'open': true,
              'time': '12-21 06:30',
              'target': {
                'kind': 'ARTICLE',
                'boardCode': 'free',
                'articleId': 12
              }
            }
          ],
          'total': 1,
          'page': 1,
          'totalPages': 1
        });
      }
      return _json({'detail': '없음'}, 404);
    });
    await tester
        .pumpWidget(MaterialApp(home: MyReportsScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('[댓글] 광고 댓글'), findsOneWidget);
    expect(find.text('접수'), findsOneWidget);
    await tester.tap(find.text('[댓글] 광고 댓글'));
    await tester.pumpAndSettle();
    expect(log, contains('GET /api/v1/boards/free/articles/12'));
  });
}
