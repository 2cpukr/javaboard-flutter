import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/account_screen.dart';
import 'package:javaboard_app/member/blocks_screen.dart';
import 'package:javaboard_app/member/member_menu.dart';
import 'package:javaboard_app/member/my_activity_screen.dart';
import 'package:javaboard_app/message/message_screen.dart';
import 'package:javaboard_app/message/message_write_screen.dart';
import 'package:javaboard_app/message/messages_screen.dart';
import 'package:javaboard_app/point/point_gift_screen.dart';
import 'package:javaboard_app/point/points_screen.dart';
import 'package:javaboard_app/point/rankings_screen.dart';

import '../support/fake_server.dart'
    show FakeBrowser, findTitle, json, loggedSession;
import '../support/word_box.dart';

Map<String, dynamic> _page(List<Map<String, dynamic>> rows) =>
    {'rows': rows, 'page': 1, 'totalPages': 1, 'total': rows.length};

const _boardJson = {
  'board': {'secretMode': 'OFF', 'listScope': 'ALL', 'reports': true},
  'permissions': {'write': true, 'reply': true, 'comment': true},
  'postForm': true,
};

Map<String, dynamic> _article(
        {Map<String, dynamic>? poll, bool? scrapped, bool mine = false}) =>
    {
      'article': {
        'id': 12,
        'title': '제목',
        'content': '본문',
        'author': '글쓴이',
        'authorKey': 'writer',
        'writtenAt': '12-20',
        'views': 1,
        'mine': mine,
      },
      'permissions': {'comment': true},
      'scrapped': scrapped,
      'poll': poll,
      'comments': {
        'items': [
          {'id': 3, 'author': '남', 'authorKey': 'other', 'content': '댓글'}
        ],
        'count': 1,
        'pages': {'current': 1, 'total': 1},
      },
    };

void main() {
  testWidgets('쪽지함: 받은·보낸·보관함 탭, 안 읽은 쪽지는 굵게, 누르면 읽기', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.url.path == '/api/v1/messages') {
        return json(_page([
          {
            'id': 7,
            'counterpart': '철수',
            'title': '안녕하세요',
            'sentAt': '12-20',
            'readAt': null,
            'received': true,
          }
        ]));
      }
      return json({
        'id': 7,
        'box': 'inbox',
        'counterpart': '철수',
        'counterpartNickname': '철수',
        'title': '안녕하세요',
        'content': '쪽지 내용',
        'sentAt': '12-20',
        'canAnswer': true,
      });
    });
    await tester
        .pumpWidget(MaterialApp(home: MessagesScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('받은 쪽지'), findsOneWidget);
    expect(find.text('보관함'), findsOneWidget);
    expect(log, contains('GET /api/v1/messages?box=inbox&page=1'));
    final title = tester.widget<Text>(find.text('안녕하세요'));
    expect(title.style!.fontWeight, FontWeight.w600);
    await tester.tap(find.text('안녕하세요'));
    await tester.pumpAndSettle();
    expect(find.text('쪽지 내용'), findsOneWidget);
    expect(find.text('답장'), findsOneWidget);
  });

  testWidgets('쪽지 읽기: 보관, 차단, 삭제', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.method == 'GET') {
        return json({
          'id': 7,
          'box': 'inbox',
          'counterpart': '철수',
          'counterpartNickname': '철수',
          'title': '제목',
          'content': '내용',
          'canAnswer': true,
          'blockable': true,
        });
      }
      return req.url.path.endsWith('/blocks') ? json([]) : json({'count': 1});
    });
    await tester
        .pumpWidget(MaterialApp(home: MessageScreen(session: session, id: 7)));
    await tester.pumpAndSettle();
    for (final (menu, item, button, expected) in [
      (false, '보관', null, 'POST /api/v1/messages/keep {"ids":[7],"keep":true}'),
      (true, '차단', '차단', 'POST /api/v1/messages/blocks {"nickname":"철수"}'),
      (false, '삭제', '삭제', 'DELETE /api/v1/messages/7'),
    ]) {
      if (menu) {
        await tester.tap(find.byTooltip('쪽지 메뉴'));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.text(item));
      await tester.pumpAndSettle();
      if (button != null) {
        await tester.tap(find.widgetWithText(FilledButton, button));
        await tester.pumpAndSettle();
      }
      expect(log, contains(expected));
    }
  });

  testWidgets('쪽지 쓰기: 적은 닉네임을 확인해 넣어 보내고 안내 문구를 보여 준다', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.url.path.endsWith('/recipients/check')) {
        return json({'nickname': '영희', 'available': true});
      }
      if (req.method == 'GET') {
        return json({
          'recipients': ['철수'],
          'title': '',
          'maxRecipients': 10,
          'notice': '민감한 정보는 쓰지 마세요.',
        });
      }
      return json({'sent': 2});
    });
    await tester.pumpWidget(
        MaterialApp(home: MessageWriteScreen(session: session, toKey: 'key1')));
    await tester.pumpAndSettle();
    expect(log.first, 'GET /api/v1/messages/compose?toKey=key1');
    expect(find.text('민감한 정보는 쓰지 마세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(0), '영희');
    await tester.enterText(find.byType(TextField).at(1), '제목');
    await tester.enterText(find.byType(TextField).at(2), '내용');
    await tester.tap(find.text('보내기'));
    await tester.pumpAndSettle();
    expect(jsonDecode(log.last.substring('POST /api/v1/messages '.length)), {
      'recipients': ['철수', '영희'],
      'title': '제목',
      'content': '내용',
    });
  });

  testWidgets('차단한 회원: 닉네임으로 차단하고 푼다', (tester) async {
    final log = <String>[];
    var blocks = [
      {'key': 'k1', 'name': '도배꾼', 'since': '12-19'}
    ];
    final session = await loggedSession(log, (req) async {
      if (req.method == 'DELETE') {
        blocks = [];
        return json(null, 204);
      }
      if (req.url.path.endsWith('/allowed')) {
        return json({
          'enabled': true,
          'allowed': true,
          'cost': 1000,
          'rules': ['한 명을 차단할 때 포인트 1,000점이 빠집니다.'],
        });
      }
      return json(blocks);
    }, info: {'memberBlocks': true});
    await tester.pumpWidget(MaterialApp(home: BlocksScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('도배꾼'), findsOneWidget);
    expect(find.text('한 명을 차단할 때 포인트 1,000점이 빠집니다.'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '광고쟁이');
    await tester.tap(find.widgetWithText(FilledButton, '차단하기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('포인트 1,000점이 빠집니다.'), findsWidgets);
    await tester.tap(find.widgetWithText(FilledButton, '차단'));
    await tester.pumpAndSettle();
    expect(log, contains('POST /api/v1/messages/blocks {"nickname":"광고쟁이"}'));
    await tester.tap(find.text('차단 풀기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '차단 풀기'));
    await tester.pumpAndSettle();
    expect(log, contains('DELETE /api/v1/messages/blocks/k1'));
    expect(find.text('차단한 회원이 없습니다.'), findsOneWidget);
  });

  testWidgets('글 보기: 내 글에는 스크랩이 없다', (tester) async {
    final session = await loggedSession(
        [], (req) async => json(_article(scrapped: false, mine: true)));
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: BoardInfo.from(_boardJson)),
    ));
    await tester.pumpAndSettle();
    expect(wordBox('수정'), findsOneWidget);
    expect(wordBox('신고'), findsNothing);
    expect(find.byTooltip('스크랩'), findsNothing);
  });

  testWidgets('글 보기: 스크랩, 신고(기타는 사유 필수), 투표', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      final path = req.url.path;
      if (path.endsWith('/report') && req.method == 'GET') {
        return json({
          'summary': '제목',
          'reasons': ['광고', '욕설'],
          'reported': false,
          'refused': false,
        });
      }
      if (path.endsWith('/poll/vote')) {
        return json({
          'message': '투표했습니다.',
          'state': {
            'title': '점심',
            'canVote': false,
            'resultsShown': true,
            'voters': 1,
            'options': [
              {
                'id': 1,
                'label': '짜장',
                'votes': 1,
                'percent': 100,
                'mine': true
              },
              {'id': 2, 'label': '짬뽕', 'votes': 0, 'percent': 0, 'mine': false},
            ],
          }
        });
      }
      if (req.method != 'GET') return json({'scrapped': true});
      return json(_article(scrapped: false, poll: {
        'title': '점심',
        'stateLine': '01-05 11:00까지',
        'about': '하나만 고를 수 있습니다.',
        'canVote': true,
        'maxChoices': 1,
        'voters': 0,
        'options': [
          {'id': 1, 'label': '짜장'},
          {'id': 2, 'label': '짬뽕'},
        ],
      }));
    });
    await tester.pumpWidget(MaterialApp(
      home: ArticleScreen(
          session: session,
          boardCode: 'free',
          articleId: 12,
          board: BoardInfo.from(_boardJson)),
    ));
    await tester.pumpAndSettle();

    // 투표는 놓치지 않게 본문보다 위에.
    expect(tester.getBottomLeft(find.text('투표하기')).dy,
        lessThan(tester.getTopLeft(find.text('본문')).dy));

    await tester.tap(find.byTooltip('스크랩'));
    await tester.pumpAndSettle();
    expect(log, contains('PUT /api/v1/boards/free/articles/12/scrap'));
    expect(find.byTooltip('스크랩 취소'), findsOneWidget);

    // 설명은 물음표 안에만, 하나만 고르는 투표는 동그란 단추.
    expect(find.text('01-05 11:00까지   0'), findsOneWidget);
    expect(tester.widget<Text>(find.text('01-05 11:00까지   0')).semanticsLabel,
        '01-05 11:00까지, 0명 참여');
    // 마감 시각과 참여 인원은 제목보다 작게.
    double size(String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;
    expect(size('01-05 11:00까지   0'), lessThan(size('점심')));
    expect(find.text('하나만 고를 수 있습니다.'), findsNothing);
    await tester.tap(find.byTooltip('점심 설명'));
    await tester.pumpAndSettle();
    expect(find.text('하나만 고를 수 있습니다.'), findsOneWidget);
    await tester.tap(find.byTooltip('점심 설명'));
    await tester.pumpAndSettle();
    expect(find.byType(RadioListTile<int>), findsNWidgets(2));

    await tester.tap(find.text('짜장'));
    await tester.tap(find.text('짬뽕'));
    await tester.pump();
    await tester.tap(find.text('투표하기'));
    await tester.pumpAndSettle();
    expect(log.last, contains('/poll/vote {"options":[2]}'));
    // 같은 줄에 표 수와 비율, 내가 고른 줄에 "나의 선택".
    expect(find.text('1표'), findsOneWidget);
    expect(find.text('100%'), findsOneWidget);
    expect(find.textContaining('나의 선택'), findsOneWidget);

    await tester.ensureVisible(wordBox('신고'));
    await tester.tap(wordBox('신고'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('기타'));
    await tester.tap(find.text('신고하기'));
    await tester.pump();
    expect(find.text('기타는 사유를 적어 주세요.'), findsOneWidget);
    await tester.tap(find.text('욕설'));
    await tester.tap(find.text('신고하기'));
    await tester.pumpAndSettle();
    expect(
        log,
        contains(
            'POST /api/v1/boards/free/articles/12/report {"reason":"욕설"}'));
  });

  testWidgets('목록에서는 닉네임을 눌러도 글이 열리고, 글 안에서 누르면 회원 메뉴', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.url.path == '/api/v1/boards/free') return json(_boardJson);
      if (req.url.path.contains('/articles/')) return json(_article());
      return json({
        'rows': [
          {'id': 1, 'title': '첫 글', 'author': '철수', 'authorKey': 'k1'}
        ],
        'page': 1,
        'totalPages': 1,
      });
    }, info: {'memberBlocks': true, 'pointGift': true});
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('free', '자유'))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('철수'));
    await tester.pumpAndSettle();
    expect(find.text('쪽지 쓰기'), findsNothing);
    expect(find.byType(ArticleScreen), findsOneWidget);
    await tester.tap(find.text('글쓴이'));
    await tester.pumpAndSettle();
    expect(find.text('쪽지 쓰기'), findsOneWidget);
    expect(find.text('포인트 선물하기'), findsOneWidget);
    expect(log, contains('GET /api/v1/messages/blocks/allowed?member=writer'));
    await tester.tap(find.text('작성글 보기'));
    await tester.pumpAndSettle();
    expect(find.text('글쓴이님의 글'), findsOneWidget);
    expect(
        log, contains('GET /api/v1/boards/free/articles?page=1&author=writer'));
  });

  testWidgets('장터 글에서 이름을 눌러 쓰는 쪽지는 글 제목으로 시작하고, 다른 게시판은 비어 있다',
      (tester) async {
    for (final (skin, start) in [('market', '제목'), ('basic', '')]) {
      final session = await loggedSession([], (req) async {
        if (req.url.path == '/api/v1/boards/free') {
          return json({..._boardJson, 'skin': skin});
        }
        return json(req.url.path.contains('/articles/')
            ? _article()
            : {
                'recipients': ['글쓴이'],
                'maxRecipients': 10
              });
      });
      await tester.pumpWidget(MaterialApp(
          key: UniqueKey(),
          home: ArticleScreen(
              session: session, boardCode: 'free', articleId: 1)));
      await tester.pumpAndSettle();
      await tester.tap(find.text('글쓴이'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('쪽지 쓰기'));
      await tester.pumpAndSettle();
      expect(
          tester
                  .widget<MessageWriteScreen>(find.byType(MessageWriteScreen))
                  .title ??
              '',
          start);
    }
  });

  testWidgets('글 목록: 검색어가 모두 짧으면 알리고, 긴 낱말이 하나 있거나 글쓴이면 찾는다. 전체 공지는 그 게시판으로 연다',
      (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.url.path == '/api/v1/boards/free') return json(_boardJson);
      if (req.url.path.contains('/articles/')) return json(_article());
      return json({
        'globalNotices': [
          {
            'boardCode': 'notice',
            'article': {'id': 99, 'title': '전체 공지', 'author': '운영자'}
          }
        ],
        'rows': [],
        'page': 1,
        'totalPages': 1,
      });
    }, info: {'minSearchWordLength': 3});
    await tester.pumpWidget(MaterialApp(
        home: ArticleListScreen(
            session: session, board: const BoardItem('free', '자유'))));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '램');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(find.text('3글자 이상인 낱말을 하나는 넣어 주세요.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '메모리 램 v4');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(
        log.last,
        contains(
            'field=TITLE_CONTENT&q=${Uri.encodeQueryComponent('메모리 램 v4')}'));
    // 닉네임은 짧아도 찾는다.
    await tester.tap(find.text('제목+내용'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('글쓴이').last);
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '구름');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(
        log.last, contains('field=AUTHOR&q=${Uri.encodeQueryComponent('구름')}'));
    await tester.tap(find.text('전체 공지'));
    await tester.pumpAndSettle();
    expect(log, contains('GET /api/v1/boards/notice/articles/99'));
  });

  testWidgets('계정 정보: 저장하면 새 토큰을 넣고, 서명이 꺼져 있으면 칸을 숨긴다', (tester) async {
    final log = <String>[];
    Map<String, dynamic> view(String nickname) => {
          'profile': {
            'username': 'me',
            'nickname': nickname,
            'email': 'me@a.com',
            'joinedAt': '2026-12-01',
            'hasPassword': true,
          },
          'emailVerificationPending': true,
          'social': [
            {'provider': 'kakao', 'label': '카카오', 'linked': true}
          ],
        };
    final session = await loggedSession(log, (req) async {
      if (req.url.path == '/api/v1/me/signature') return json({}, 404);
      if (req.method == 'PUT') {
        return json({
          'profile': view('새이름'),
          'tokens': {'accessToken': 'new', 'refreshToken': 'r2'}
        });
      }
      return json(view('나'));
    });
    tester.view.physicalSize = const Size(800, 4000);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(home: AccountScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('이메일 인증을 기다리고 있습니다.'), findsOneWidget);
    expect(find.text('서명'), findsNothing);
    expect(find.text('연동 해제'), findsOneWidget);
    await tester.enterText(find.byType(TextField).first, '새이름');
    await tester.tap(find.widgetWithText(FilledButton, '저장'));
    await tester.pumpAndSettle();
    expect(log.last, startsWith('PUT /api/v1/me/profile'));
    expect(await session.api.tokens.accessToken(), 'new');
    expect(session.nickname, '새이름');
  });

  /// 카카오만 연동된 회원의 계정 정보 화면. 요청은 [log]에 남깁니다.
  Future<void> openSocial(WidgetTester tester, List<String> log,
      {required bool hasPassword,
      Stream<Uri>? links,
      Future<bool> Function(Uri)? openBrowser}) async {
    final session = await loggedSession(log, (req) async {
      if (req.url.path == '/api/v1/me/signature') return json({}, 404);
      if (openBrowser != null && req.method == 'POST') {
        return json({'path': '/app/social/naver/link?ticket=t'});
      }
      if (req.method != 'GET') return json({'message': '비밀번호가 틀렸습니다.'}, 400);
      return json({
        'profile': {
          'username': 'me',
          'nickname': '나',
          'email': 'me@a.com',
          'joinedAt': '2026-12-01',
          'hasPassword': hasPassword,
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
      });
    });
    tester.view.physicalSize = const Size(1080, 4000);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(MaterialApp(
        home: AccountScreen(
            session: session, links: links, openBrowser: openBrowser)));
    await tester.pumpAndSettle();
  }

  /// '연동하기'를 누르고 비밀번호로 확인해 브라우저를 엽니다.
  Future<void> startLink(WidgetTester tester) async {
    await tester.tap(find.text('연동하기'));
    await tester.pumpAndSettle();
    await tester.enterText(
        find.descendant(
            of: find.byType(AlertDialog), matching: find.byType(TextField)),
        'typed');
    await tester.tap(find.widgetWithText(FilledButton, '연동하기'));
    await tester.pumpAndSettle();
  }

  testWidgets('SNS 연동을 마치거나 거절되어 브라우저에서 돌아오면 그 결과를 알린다', (tester) async {
    final browser = FakeBrowser();
    await openSocial(tester, [],
        hasPassword: true, links: browser.links, openBrowser: browser.open);
    for (final (result, text) in [
      ('linked=true', '연동했습니다.'),
      ('error=taken', '이미 다른 계정에 연동된 SNS 계정입니다.'),
      ('error=linked', '이미 연동된 SNS입니다. 연동을 해제한 뒤 다시 연동하세요.'),
      ('error=failed', 'SNS 연동을 완료하지 못했습니다. 다시 시도하세요.'),
    ]) {
      await startLink(tester);
      expect('${browser.opened.last}',
          'http://server/app/social/naver/link?ticket=t');
      expect(find.text('브라우저에서 연동을 마치고 돌아와 주세요.'), findsOneWidget);
      await browser.back(tester, result);
      expect(find.text(text), findsOneWidget);
    }
    // 연 적이 없을 때 들어온 앱 주소는 다른 앱이 연 것일 수 있어 넘깁니다.
    await browser.back(tester, 'linked=true');
    expect(find.text('연동했습니다.'), findsNothing);
  });

  testWidgets('SNS 연동에서 브라우저를 열지 못하면 알린다', (tester) async {
    await openSocial(tester, [],
        hasPassword: true,
        links: const Stream.empty(),
        openBrowser: (_) async => false);
    await startLink(tester);
    expect(find.text('브라우저를 열지 못했습니다.'), findsOneWidget);
  });

  testWidgets('보안: SNS 연동과 풀기는 비밀번호를 물어 함께 보낸다', (tester) async {
    final log = <String>[];
    await openSocial(tester, log, hasPassword: true);
    await tester.tap(find.text('연동하기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(log.where((line) => !line.startsWith('GET')), isEmpty);

    for (final (button, request) in [
      ('연동하기', 'POST /api/v1/me/social/naver/link'),
      ('연동 해제', 'DELETE /api/v1/me/social/kakao'),
    ]) {
      await tester.tap(find.text(button));
      await tester.pumpAndSettle();
      await tester.enterText(
          find.descendant(
              of: find.byType(AlertDialog), matching: find.byType(TextField)),
          'typed');
      await tester.tap(find.widgetWithText(FilledButton, button));
      await tester.pumpAndSettle();
      expect(log.last, '$request {"password":"typed"}');
    }
  });

  testWidgets('내 활동·포인트·순위 화면이 서버 값을 보여 준다', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      switch (req.url.path) {
        case '/api/v1/me/points':
          return json({
            ..._page([
              {'description': '출석체크', 'time': '12-20', 'delta': 10}
            ]),
            'balance': 120,
            'expiringSoon': 5,
            'soonDays': 30,
          });
        case '/api/v1/rankings':
          return json({
            'from': '2026-12-07',
            'to': '2026-12-13',
            'boards': [
              {
                'label': '포인트',
                'unit': '점',
                'places': [
                  {'rank': 1, 'name': '철수', 'key': 'k1', 'score': 300}
                ]
              }
            ],
          });
      }
      return json(_page([
        {
          'boardCode': 'free',
          'boardName': '자유',
          'articleId': 12,
          'title': '내가 쓴 글',
          'date': '12-20',
          'comments': 2,
        }
      ]));
    });
    await tester
        .pumpWidget(MaterialApp(home: MyActivityScreen(session: session)));
    await tester.pumpAndSettle();
    expect(findTitle('내가 쓴 글'), findsOneWidget);
    expect(log, contains('GET /api/v1/me/articles?page=1'));

    await tester.pumpWidget(MaterialApp(home: PointsScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('120점'), findsOneWidget);
    expect(find.text('+10'), findsOneWidget);
    expect(find.text('30일 안에 5점이 사라집니다.'), findsOneWidget);

    await tester
        .pumpWidget(MaterialApp(home: RankingsScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('300점'), findsOneWidget);
    await tester.tap(find.text('지난달'));
    await tester.pumpAndSettle();
    expect(log.last, 'GET /api/v1/rankings?period=month');
  });

  testWidgets('이름 메뉴: 차단 조건을 채울 때만 차단하기, 차단 기능이 꺼졌으면 묻지 않음', (tester) async {
    const author = Author(name: '철수', key: 'k1');
    for (final (info, allowed, shown) in [
      ({'memberBlocks': false}, true, false),
      ({'memberBlocks': true}, false, false),
      ({'memberBlocks': true}, true, true),
    ]) {
      final log = <String>[];
      final session = await loggedSession(
          log,
          (req) async => req.method == 'POST'
              ? json([], 201)
              : json({'enabled': true, 'allowed': allowed, 'cost': 1000}),
          info: info);
      late BuildContext ctx;
      await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) {
        ctx = context;
        return const Scaffold();
      })));
      showMemberMenu(ctx, session, author);
      await tester.pumpAndSettle();
      expect(find.text('차단하기'), shown ? findsOneWidget : findsNothing);
      expect(log.any((l) => l.contains('/allowed')), info['memberBlocks']);
      expect(find.text('포인트 선물하기'), findsNothing);
      if (shown) {
        await tester.tap(find.text('차단하기'));
        await tester.pumpAndSettle();
        expect(
            find.text('철수님을 차단할까요? 서로 쪽지를 보낼 수 없고 글·댓글 내용이 가려집니다. '
                '포인트 1,000점이 빠집니다.'),
            findsOneWidget);
        await tester.tap(find.widgetWithText(FilledButton, '차단'));
        await tester.pumpAndSettle();
        expect(log, contains('POST /api/v1/messages/blocks {"nickname":"철수"}'));
      }
    }
  });

  testWidgets('차단 관리: 차단 기능이 꺼져도 이미 차단한 회원은 푼다', (tester) async {
    final log = <String>[];
    final session = await loggedSession(
        log,
        (req) async => req.method == 'DELETE'
            ? json(null, 204)
            : json([
                {'key': 'k1', 'name': '도배꾼', 'since': '12-19'}
              ]));
    await tester.pumpWidget(MaterialApp(home: BlocksScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.textContaining('지금은 회원 차단을 쓰지 않아'), findsOneWidget);
    expect(find.text('차단하기'), findsNothing);
    expect(log.any((l) => l.contains('/allowed')), isFalse);
    await tester.tap(find.text('차단 풀기'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '차단 풀기'));
    await tester.pumpAndSettle();
    expect(log, contains('DELETE /api/v1/messages/blocks/k1'));
  });

  testWidgets('차단 관리: 조건을 못 채우면 규칙과 안내만', (tester) async {
    final session = await loggedSession(
        [],
        (req) async => req.url.path.endsWith('/allowed')
            ? json({
                'enabled': true,
                'allowed': false,
                'rules': ['가입한 지 90일이 지나야 차단할 수 있습니다.'],
              })
            : json([]),
        info: {'memberBlocks': true});
    await tester.pumpWidget(MaterialApp(home: BlocksScreen(session: session)));
    await tester.pumpAndSettle();
    expect(find.text('가입한 지 90일이 지나야 차단할 수 있습니다.'), findsOneWidget);
    expect(find.text('지금은 차단 규칙을 채우지 못해 회원을 차단할 수 없습니다.'), findsOneWidget);
    expect(find.text('차단하기'), findsNothing);
  });

  testWidgets('포인트 선물하기: 합계를 보이고, 모자라면 알리고, 보낸다', (tester) async {
    final log = <String>[];
    final session = await loggedSession(log, (req) async {
      if (req.method == 'POST') {
        return json(
            {'nickname': '철수', 'points': 10000, 'fee': 1000, 'balance': 1445},
            201);
      }
      return json({
        'balance': 12450,
        'rules': {
          'feePercent': 10,
          'limitDays': 3,
          'limitCount': 1,
          'min': 1000,
          'max': 50000,
          'minLevel': 2,
          'messageCost': 5,
        },
        'giftsLeft': 1,
      });
    }, info: {'pointGift': true});
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: PointGiftScreen(session: session, to: '철수'))));
    await tester.pumpAndSettle();
    expect(find.text('3일에 1번 (남은 1번)'), findsOneWidget);
    expect(find.text('1,000~50,000점'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '20000');
    await tester.pump();
    expect(
        find.text(
            '받는 회원 +20,000점, 내 포인트 −22,000점 (수수료 2,000점 포함), 9,550점 모자랍니다'),
        findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), '10000');
    await tester.enterText(find.byType(TextField).at(2), '고마워요');
    await tester.pump();
    expect(find.text('받는 회원 +10,000점, 내 포인트 −11,005점 (수수료 1,000점, 쪽지 5점 포함)'),
        findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, '선물하기'));
    await tester.pumpAndSettle();
    expect(
        log,
        contains(
            'POST /api/v1/me/points/gift {"nickname":"철수","points":10000,"message":"고마워요"}'));
  });

  testWidgets('내 포인트: 선물하기가 켜졌을 때만 버튼', (tester) async {
    for (final on in [false, true]) {
      final session = await loggedSession(
          [],
          (req) async => json({
                'balance': 1200,
                'rows': [],
                'page': 1,
                'totalPages': 1,
                'total': 0
              }),
          info: {'pointGift': on});
      await tester
          .pumpWidget(MaterialApp(home: PointsScreen(session: session)));
      await tester.pumpAndSettle();
      expect(find.text('1,200점'), findsOneWidget);
      expect(find.text('선물하기'), on ? findsOneWidget : findsNothing);
    }
  });
}
