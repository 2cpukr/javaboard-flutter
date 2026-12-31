import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/upload_toast.dart';

import '../support/fake_server.dart' show json, signedIn, phone;

/// 로그인한 세션. GET이 아닌 요청은 "METHOD 경로 본문"으로 [sent]에 남깁니다.
Future<Session> _session(
        List<String> sent, Object? Function(http.Request) get) =>
    signedIn((req) async {
      if (req.method == 'GET') return json(get(req));
      sent.add('${req.method} ${req.url.path} ${req.body}');
      return req.method == 'POST' ? json({'id': 9}, 201) : json(null, 204);
    });

Map<String, dynamic> _article(Map<String, dynamic> skin,
        {List<Map<String, dynamic>> comments = const []}) =>
    {
      'article': {
        'id': 12,
        'title': '제목',
        'content': '본문',
        'author': '나',
        'writtenAt': '2026-12-21',
        'views': 3,
        'mine': true,
        'canReply': true,
        'secret': false,
      },
      'permissions': {'comment': true, 'reply': true},
      'skin': skin,
      'comments': {
        'items': comments,
        'count': comments.length,
        'pages': {'current': 1, 'total': 1},
      },
    };

Map<String, dynamic> _board(String skin, [List<Object> fields = const []]) => {
      'board': {'secretMode': 'NONE', 'listScope': 'ALL'},
      'permissions': {'write': true, 'reply': true, 'comment': true},
      'postForm': true,
      'skin': skin,
      'fields': fields,
    };

void main() {
  testWidgets('질문답변: 질문한 회원이 답변을 채택한다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(
        sent,
        (_) => _article({
              'question': {'reward': 100, 'chosenId': null, 'asker': true}
            }, comments: [
              {
                'id': 5,
                'author': '남',
                'writtenAt': '12-21',
                'content': '답변입니다',
                'canReply': true
              }
            ]));
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'qna', articleId: 12)));
    await tester.pumpAndSettle();
    expect(
        find.textContaining('채택 되면 100P', findRichText: true), findsOneWidget);
    // 댓글 메뉴를 열지 않고 그 자리에서 채택합니다.
    await tester.tap(find.text('채택'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '채택'));
    await tester.pumpAndSettle();
    expect(
        sent, ['POST /api/v1/boards/qna/articles/12/answer {"commentId":5}']);
  });

  testWidgets('질문답변: 기간이 지난 질문은 채택하기 전에 포인트가 없다고 알린다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(
        sent,
        (_) => _article({
              'question': {
                'reward': 0,
                'overReward': 300,
                'note': '기간 지남',
                'chooseNote': '포인트는 지급되지 않습니다.',
                'chosenId': null,
                'asker': true
              },
            }, comments: [
              {
                'id': 5,
                'author': '남',
                'writtenAt': '12-21',
                'content': '답변입니다',
                'canReply': true
              }
            ]));
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'qna', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('300P 기간 지남'), findsOneWidget);
    await tester.tap(find.text('채택'));
    await tester.pumpAndSettle();
    expect(find.textContaining('포인트는 지급되지 않습니다.'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testWidgets('질문답변: 채택된 답변을 질문 아래에도 보이고, 댓글은 제자리에 표시와 함께 있다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    Map<String, Object?> comment(int id, String text,
            [Map<String, Object?> more = const {}]) =>
        {
          'id': id,
          'author': '회원$id',
          'writtenAt': '12-21',
          'content': text,
          ...more
        };
    Future<void> open(Map<String, Object?> chosen) async {
      final session = await _session(
          [],
          (_) => _article({
                'question': {'reward': 100, 'chosenId': 6, 'asker': false}
              }, comments: [
                comment(5, '다른 답변'),
                comment(6, '좋은 답변', chosen),
              ]));
      await tester.pumpWidget(MaterialApp(
          home: ArticleScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'qna',
              articleId: 12)));
      await tester.pumpAndSettle();
    }

    await open({});
    expect(find.text('좋은 답변'), findsNWidgets(2));
    expect(find.text('댓글에서 보기'), findsOneWidget);
    expect(tester.getTopLeft(find.text('좋은 답변').first).dy,
        lessThan(tester.getTopLeft(find.text('다른 답변')).dy));

    // 볼 수 없는 비밀 댓글은 위로 옮겨 보이지 않습니다.
    await open({'hidden': true, 'content': ''});
    expect(find.text('댓글에서 보기'), findsNothing);
    expect(find.text('비밀글입니다.'), findsOneWidget);
  });

  testWidgets('글쓰기: 스킨의 칸 뒤에 단위, 설명은 물음표를 눌러야 보인다. 서버가 안 주면 없다',
      (tester) async {
    phone(tester, size: const Size(800, 4000));
    final session = await _session([], (_) => null);
    Future<void> open(Map<String, Object?> more) async {
      await tester.pumpWidget(MaterialApp(
          home: ArticleWriteScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'qna',
              board: BoardInfo.from(_board('qna', [
                {
                  'name': 'reward',
                  'label': '채택 포인트',
                  'kind': 'NUMBER',
                  'required': false,
                  'choices': [],
                  ...more
                }
              ])))));
      await tester.pumpAndSettle();
    }

    await open({'unit': 'P', 'note': '채택된 회원이 받습니다.'});
    expect(find.text('P'), findsOneWidget);
    expect(find.text('채택된 회원이 받습니다.'), findsNothing);
    await tester.tap(find.byTooltip('채택 포인트 설명'));
    await tester.pumpAndSettle();
    expect(find.text('채택된 회원이 받습니다.'), findsOneWidget);

    await open({});
    expect(find.text('P'), findsNothing);
    expect(find.byTooltip('채택 포인트 설명'), findsNothing);
  });

  testWidgets('장터: 끝난 글을 지난 글로 채워 끌어 올리고, 새 글이 열린다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(
        sent,
        (req) => switch (req.url.path) {
              '/api/v1/boards/market' => _board('market'),
              '/api/v1/boards/market/articles/12/relist' => {
                  'note': '올리면 100점을 씁니다.'
                },
              '/api/v1/boards/market/articles/9' => _article({
                  'trade': {'status': 'SELLING', 'seller': true}
                }),
              '/api/v1/boards/market/articles/12/seller-counts' => {
                  'posted': 12,
                  'sold': 9,
                  'held': 1,
                  'unsold': 2
                },
              _ => _article({
                  'trade': {
                    'status': 'SOLD',
                    'seller': true,
                    'counted': true,
                    'relist': {'now': true, 'postId': null, 'from': null}
                  }
                }),
            });
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            session: session, boardCode: 'market', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('완료 9'), findsNothing);
    await tester.tap(find.byTooltip('판매자의 판매 기록'));
    await tester.pumpAndSettle();
    for (final count in ['판매 12', '완료 9', '보류 1', '미판매 2']) {
      expect(find.text(count), findsOneWidget);
    }
    expect(find.textContaining('거래를 보증하지 않습니다'), findsOneWidget);
    await tester.tapAt(const Offset(400, 3000));
    await tester.pumpAndSettle();
    await tester.tap(find.text('끌어 올리기'));
    await tester.pumpAndSettle();
    expect(find.text('올리면 100점을 씁니다.'), findsNothing);
    await tester.tap(find.byTooltip('끌어 올리기 설명'));
    await tester.pumpAndSettle();
    expect(find.text('올리면 100점을 씁니다.'), findsOneWidget);
    await tester.tapAt(const Offset(400, 3000));
    await tester.pumpAndSettle();
    expect(find.text('올리면 100점을 씁니다.'), findsNothing);
    expect(find.widgetWithText(TextField, '제목'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, '끌어 올리기'));
    await tester.pumpAndSettle();
    expect(sent.single,
        startsWith('POST /api/v1/boards/market/articles/12/relist {'));
    expect(sent.single, allOf(contains('"제목"'), contains('"본문"')));
    expect(find.text('보류'), findsOneWidget);
  });

  testWidgets('장터: 끌어 올릴 수 없으면 까닭만 알리고, 남의 글에는 단추가 없다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final session = await _session(
        [],
        (_) => _article({
              'trade': {
                'status': 'UNSOLD',
                'seller': true,
                'counted': false,
                'dealer': true,
                'relist': {'now': false, 'postId': null, 'from': '2027-01-02'}
              }
            }));
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            session: session, boardCode: 'market', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('2027-01-02부터 끌어 올릴 수 있습니다.'), findsOneWidget);
    expect(find.text('끌어 올리기'), findsNothing);
    expect(find.text('판매자'), findsNothing);
    expect(find.byTooltip('판매자의 판매 기록'), findsNothing);
  });

  testWidgets('장터: 판매중만 체크 버튼으로 목록을 거르고 다시 누르면 모두', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final asked = <String>[];
    final session = await _session([], (req) {
      asked.add('${req.url}');
      return req.url.path.endsWith('/articles')
          ? {'rows': [], 'page': 1, 'totalPages': 1}
          : {
              ..._board('market'),
              'openState': {'key': 'SELLING', 'label': '판매중'}
            };
    });
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('market', '장터'))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('판매중만'));
    await tester.pumpAndSettle();
    expect(asked.last, contains('state=SELLING'));
    await tester.tap(find.text('판매중만'));
    await tester.pumpAndSettle();
    expect(asked.last, isNot(contains('state=')));
  });

  testWidgets('장터: 켜 둔 체크 버튼으로 열리고, 바꾸면 서버에 저장한다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final asked = <String>[];
    final sent = <String>[];
    final session = await _session(sent, (req) {
      asked.add('${req.url}');
      return req.url.path.endsWith('/articles')
          ? {'rows': [], 'page': 1, 'totalPages': 1}
          : {
              ..._board('market'),
              'openState': {'key': 'selling', 'label': '판매중'},
              'sellerFilter': true,
              'listChoice': {'state': null, 'general': true}
            };
    });
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('market', '장터'))));
    await tester.pumpAndSettle();
    expect(asked.lastWhere((url) => url.contains('/articles')),
        allOf(contains('general=true'), isNot(contains('state='))));
    expect(sent, isEmpty);
    await tester.tap(find.text('판매중만'));
    await tester.pumpAndSettle();
    expect(asked.last, allOf(contains('general=true'), contains('state=')));
    expect(session.edited.choices, 0);
    await tester.tap(find.text('일반판매'));
    await tester.pumpAndSettle();
    expect(session.edited.choices, 1, reason: '첫 화면을 새로 받음');
    expect(asked.last, isNot(contains('general')));
    expect(sent, [
      'PUT /api/v1/boards/market/list-choice {"state":"selling","general":true}',
      'PUT /api/v1/boards/market/list-choice {"state":"selling","general":false}',
    ]);
  });

  testWidgets('장터: 판매자 그룹이 없으면 일반판매가 없고, 옛 서버에는 저장하지 않는다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(
        sent,
        (req) => req.url.path.endsWith('/articles')
            ? {'rows': [], 'page': 1, 'totalPages': 1}
            : {
                ..._board('market'),
                'openState': {'key': 'selling', 'label': '판매중'}
              });
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('market', '장터'))));
    await tester.pumpAndSettle();
    expect(find.text('일반판매'), findsNothing);
    await tester.tap(find.text('판매중만'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
  });

  testWidgets('장터: 물음표를 누르면 규칙이 나오고, 규칙이 없으면 물음표도 없다', (tester) async {
    phone(tester);
    var rules = ['댓글을 달아 두면 알림을 받습니다.', '거래를 보증하지 않습니다.'];
    final session = await _session(
        [],
        (_) => _article({
              'trade': {'status': 'SELLING', 'seller': false, 'rules': rules}
            }));
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(
          home: ArticleScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'market',
              articleId: 12)));
      await tester.pumpAndSettle();
    }

    await open();
    expect(find.text(rules.first), findsNothing);
    await tester.tap(find.byTooltip('장터 규칙 설명'));
    await tester.pumpAndSettle();
    expect(find.text(rules.first), findsOneWidget);
    expect(find.text(rules.last), findsOneWidget);
    rules = [];
    await open();
    expect(find.byTooltip('장터 규칙 설명'), findsNothing);
  });

  testWidgets('장터: 판 회원이 거래 상태를 바꾸고, 끝내는 상태는 한 번 더 묻는다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(
        sent,
        (_) => _article({
              'trade': {'status': 'SELLING', 'seller': true}
            }));
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            session: session, boardCode: 'market', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('판매중'), findsOneWidget);
    expect(tester.getTopLeft(find.text('판매중')).dy,
        lessThan(tester.getTopLeft(find.text('본문')).dy),
        reason: '웹처럼 본문보다 먼저');
    await tester.tap(find.text('보류'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('완료'));
    await tester.pumpAndSettle();
    expect(find.textContaining('비밀글이 되어'), findsOneWidget);
    expect(find.textContaining('돌려받'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, '완료'));
    await tester.pumpAndSettle();
    expect(sent, [
      'PUT /api/v1/boards/market/articles/12/market-status {"status":"HOLD"}',
      'PUT /api/v1/boards/market/articles/12/market-status {"status":"SOLD"}',
    ]);
  });

  testWidgets('장터: 끝내기 전에 서버의 말로 묻고, 끝난 글은 되돌리지 못한다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    var trade = <String, Object?>{
      'status': 'HOLD',
      'seller': true,
      'closingQuestion': '거래를 끝낼까요? 되돌릴 수 없습니다. 끝내면 20점을 돌려받습니다.',
    };
    final session = await _session(sent, (_) => _article({'trade': trade}));
    Future<void> open() async {
      await tester.pumpWidget(MaterialApp(
          home: ArticleScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'market',
              articleId: 12)));
      await tester.pumpAndSettle();
    }

    await open();
    await tester.tap(find.text('미판매'));
    await tester.pumpAndSettle();
    expect(find.textContaining('끝내면 20점을 돌려받습니다.'), findsOneWidget);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);

    for (final (status, label) in [
      ('SOLD', '완료'),
      ('UNSOLD', '미판매'),
      ('RELISTED', '끌어 올림')
    ]) {
      trade = {'status': status, 'seller': true};
      await open();
      expect(find.text(label), findsOneWidget);
      expect(find.text('판매중'), findsNothing);
      expect(find.text('보류'), findsNothing);
    }
  });

  testWidgets('구인: 올린 회원이 공고를 마감하고, 남의 글에는 버튼이 없다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    var poster = true;
    final session = await _session(
        sent,
        (_) => _article({
              'job': {
                'deadline': '2026-12-31',
                'closed': false,
                'expired': false,
                'poster': poster
              }
            }));
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'jobs', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('모집중'), findsOneWidget);
    await tester.tap(find.text('마감'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '마감'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/boards/jobs/articles/12/close ']);

    poster = false;
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            key: UniqueKey(),
            session: session,
            boardCode: 'jobs',
            articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.text('마감'), findsNothing);
  });

  testWidgets('AI가 광고로 보고 닫은 내 글: 까닭을 보이고, 광고가 아니라고 알린다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[];
    var state = 'CLOSED';
    final session =
        await _session(sent, (_) => {..._article({}), 'heldAd': state});
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'free', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.textContaining('AI가', findRichText: true), findsWidgets);
    state = 'OBJECTED';
    await tester.tap(find.text('광고가 아닙니다'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/boards/free/articles/12/not-ad ']);
    expect(find.text('광고가 아닙니다'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI가 광고로 보고 닫은 내 댓글: 댓글 아래에 안내, 광고가 아니라고 알린다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[];
    var state = 'CLOSED';
    final session = await _session(
        sent,
        (_) => {
              ..._article({}),
              'comments': {
                'count': 1,
                'items': [
                  {
                    'id': 34,
                    'author': '나',
                    'content': '더 싸게 알려 드려요',
                    'secret': true,
                    'mine': true,
                    'heldAd': state,
                  }
                ],
                'pages': {'current': 1, 'total': 1},
              },
            });
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'free', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.textContaining('비밀 댓글로', findRichText: true), findsWidgets);
    state = 'OBJECTED';
    await tester.tap(find.text('광고가 아닙니다'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/boards/free/articles/12/comments/34/not-ad ']);
    expect(find.text('광고가 아닙니다'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('목록: 스킨 딱지를 보이고, 한줄 게시판은 아래 칸으로 바로 쓴다', (tester) async {
    final sent = <String>[];
    var skin = 'market';
    final session = await _session(
        sent,
        (req) => req.url.path.endsWith('/articles')
            ? {
                'rows': [
                  {
                    'id': 1,
                    'title': '램 팝니다',
                    'secret': true,
                    'author': '남',
                    'authorKey': 'k1',
                    'date': '12-21'
                  },
                  {
                    'id': 2,
                    'title': '내 한 줄',
                    'author': '나',
                    'date': '12-21',
                    'mine': true
                  },
                ],
                'badges': {
                  '1': {'text': '완료', 'done': true, 'letter': '완'}
                },
                'page': 1,
                'totalPages': 1,
              }
            : _board(skin));
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('free', '게시판'))));
    await tester.pumpAndSettle();
    // 지나간 글: 상태 이름 대신 제목 앞의 글자 상자, 자물쇠도 없음.
    expect(find.widgetWithText(PastBox, '완'), findsOneWidget);
    expect(tester.getSize(find.byType(PastBox)), const Size(20, 20));
    expect(find.bySemanticsLabel('비밀글'), findsNothing);
    expect(find.text('완료'), findsNothing);
    expect(find.byTooltip('내 글'), findsNothing);

    skin = 'oneline';
    session.api.forgetRecent();
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            key: UniqueKey(),
            session: session,
            board: const BoardItem('free', '게시판'))));
    await tester.pumpAndSettle();
    expect(find.byTooltip('글쓰기'), findsNothing);
    expect(find.byTooltip('내 글'), findsOneWidget);
    // 글 화면이 없는 한줄 게시판은 목록에서 회원 메뉴를 엽니다.
    await tester.tap(find.text('남'));
    await tester.pumpAndSettle();
    expect(find.text('작성글 보기'), findsOneWidget);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).last, '오늘도 좋은 하루');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    if (sent.isEmpty) {
      await tester.tap(find.byIcon(Icons.send));
      await tester.pumpAndSettle();
    }
    expect(sent, ['POST /api/v1/boards/free/lines {"text":"오늘도 좋은 하루"}']);
  });

  testWidgets('글쓰기: 스킨이 받는 칸을 보이고 extras로 보낸다', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final sent = <String>[];
    final session = await _session(sent, (_) => null);
    await tester.pumpWidget(MaterialApp(
        home: ArticleWriteScreen(
            session: session,
            boardCode: 'jobs',
            board: BoardInfo.from(_board('jobs', [
              {
                'name': 'place',
                'label': '근무지',
                'kind': 'TEXT',
                'required': false,
                'choices': []
              },
              {
                'name': 'type',
                'label': '고용 형태',
                'kind': 'TEXT',
                'required': true,
                'choices': ['정규직', '계약직']
              },
            ])))));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('고용 형태 (필수)'), findsOneWidget);
    await tester.enterText(find.widgetWithText(TextField, '제목'), '구합니다');
    await tester.enterText(find.widgetWithText(TextField, '내용'), '서버 관리자');
    await tester.enterText(find.widgetWithText(TextField, '근무지'), '서울');
    await tester.tap(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.pumpAndSettle();
    expect(sent.single, startsWith('POST /api/v1/boards/jobs/articles '));
    expect(jsonDecode(sent.single.split(' ').skip(2).join(' '))['extras'],
        {'place': '서울'});
  });

  test('파일 올리기: 보낸 크기를 조각마다 알리고 끝에는 전체 크기와 같다', () async {
    final api = ApiClient(
        baseUrl: 'http://server',
        client: MockClient.streaming((req, body) async {
          await body.drain<void>();
          return http.StreamedResponse(
              Stream.value(utf8.encode('{"id":3}')), 201);
        }));
    final seen = <(int, int)>[];
    final res = await api.sendWithFiles(
        'POST',
        '/api/v1/boards/free/articles',
        'article',
        {'title': '제목'},
        [UploadFile('a.bin', List.filled(200 * 1024, 7))],
        onProgress: (sent, total) => seen.add((sent, total)));
    expect(res, {'id': 3});
    expect(seen.length, greaterThan(3));
    expect(seen.last.$1, seen.last.$2);
    expect(seen.last.$2, greaterThan(200 * 1024));
    expect(
        UploadToast.label(5662310, 12582912), '파일 올리는 중 45% (5.4MB / 12.0MB)');
    expect(UploadToast.label(0, 0), '파일 올리는 중');
  });

  testWidgets('진행 표시 토스트: 파일 버튼 가까이에 뜨고 닫으면 사라진다', (tester) async {
    final near = GlobalKey();
    late BuildContext context;
    await tester
        .pumpWidget(MaterialApp(home: Scaffold(body: Builder(builder: (c) {
      context = c;
      return Align(
          alignment: Alignment.topLeft,
          child: OutlinedButton(
              key: near, onPressed: () {}, child: const Text('사진·파일')));
    }))));
    final toast = UploadToast.show(context, near: near)..update(50, 100);
    await tester.pump();
    final text = find.text('파일 올리는 중 50% (0.0MB / 0.0MB)');
    expect(text, findsOneWidget);
    final gap =
        tester.getTopLeft(text).dy - tester.getBottomLeft(find.byKey(near)).dy;
    expect(gap, inInclusiveRange(0, 40));
    toast.close();
    await tester.pump();
    expect(text, findsNothing);
  });

  testWidgets('목록: 조회수·추천수와 비밀글 자물쇠를 보인다', (tester) async {
    final session = await _session(
        [],
        (req) => req.url.path.endsWith('/articles')
            ? {
                'rows': [
                  {
                    'id': 1,
                    'title': '추천 받은 글',
                    'author': '남',
                    'date': '12-21',
                    'views': 456,
                    'recommends': 9
                  },
                  {
                    'id': 2,
                    'title': '비밀글',
                    'author': '남',
                    'date': '12-21',
                    'views': 3,
                    'secret': true
                  },
                ],
                'page': 1,
                'totalPages': 1,
              }
            : _board(''));
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('free', '게시판'))));
    await tester.pumpAndSettle();
    // 조회와 추천은 글을 열면 보입니다.
    expect(find.textContaining('456'), findsNothing);
    expect(find.text('9'), findsNothing);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
  });

  testWidgets('글 보기: 서명을 보이고, 주소 복사는 비밀글이 아닐 때만', (tester) async {
    phone(tester, size: const Size(800, 4000));
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add('${(call.arguments as Map)['text']}');
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    var secret = false;
    final session = await _session([], (_) {
      final body = _article({});
      (body['article'] as Map<String, dynamic>)
        ..['secret'] = secret
        ..['authorSignature'] = [
          {'text': '내 서명 '},
          {'text': 'https://example.com', 'href': 'https://example.com'}
        ];
      return body;
    });
    await tester.pumpWidget(MaterialApp(
        home:
            ArticleScreen(session: session, boardCode: 'free', articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.textContaining('내 서명', findRichText: true), findsOneWidget);
    await tester.tap(find.byTooltip('URL'));
    await tester.pumpAndSettle();
    expect(copied, ['http://server/boards/free/12']);
    expect(find.text('글 주소를 복사했습니다.'), findsOneWidget);

    secret = true;
    await tester.pumpWidget(MaterialApp(
        home: ArticleScreen(
            key: UniqueKey(),
            session: session,
            boardCode: 'free',
            articleId: 12)));
    await tester.pumpAndSettle();
    expect(find.byTooltip('URL'), findsNothing);
  });
}
