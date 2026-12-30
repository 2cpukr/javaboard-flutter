import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/word_box.dart';
import 'package:javaboard_app/board/skin_panel.dart';
import 'package:javaboard_app/auth/register_screen.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/board/read_posts.dart';
import 'package:javaboard_app/giveaway/giveaway_line.dart';
import 'package:javaboard_app/giveaway/giveaway_panel.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

/// 목록의 줄 높이와 맨 위 줄의 색, 회원가입 칸 밑의 글.
void main() {
  setUpAll(loadPhoneFont);

  const long = '여러 낱말로 된 아주 긴 제목이라 두 줄로도 다 들어가지 않아 뒤가 줄임표로 잘리는 글입니다 ';
  Map<String, Object?> row(int id, String title,
          [Map<String, Object?> more = const {}]) =>
      {'id': id, 'title': title, 'author': '글쓴이', 'date': '12-21', ...more};

  testWidgets('공지 표시: 첫 화면의 공지와 목록 맨 위의 공지에 같은 i가 붙고, 제자리의 글과 다른 글에는 없다',
      (tester) async {
    phone(tester, size: const Size(360, 1200));
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles': {
        'notices': [
          row(1, '공지로 올린 글', {'notice': true})
        ],
        'rows': [
          row(2, '보통 글'),
          row(1, '공지로 올린 글', {'notice': true}),
        ],
        'page': 1,
        'totalPages': 1,
      },
    });
    await show(
        tester,
        Material(
          child: Column(children: [
            for (final article in [
              row(1, '공지로 올린 글', {'notice': true}),
              row(2, '보통 글'),
            ])
              FeedRow.fromHome(session, {
                'boardCode': 'free',
                'boardName': '자유게시판',
                'article': article,
              }),
          ]),
        ));
    expect(find.byType(NoticeMark), findsOneWidget);
    expect(find.bySemanticsLabel(RegExp('^공지\n공지로 올린 글')), findsOneWidget,
        reason: '읽어 줌');
    Size tile(String title) => tester.getSize(find.ancestor(
        of: find.text(title), matching: find.byType(ArticleTile)));
    expect(tile('공지로 올린 글'), tile('보통 글'), reason: '표시가 줄 높이를 바꾸지 않음');

    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    expect(findTitle('공지로 올린 글'), findsNWidgets(2));
    expect(find.byType(NoticeMark), findsOneWidget);
  });

  testWidgets('댓글 수는 제목 바로 뒤에 붙고, 제목이 길면 제목만 줄어든다', (tester) async {
    phone(tester, size: const Size(360, 1200));
    ReadPosts.store = MemoryReadPostStore({2: (comments: 1, last: 1)});
    addTearDown(() => ReadPosts.store = MemoryReadPostStore());
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles': {
        'rows': [
          row(1, '짧은 글', {'comments': 3}),
          row(2, long * 3, {'comments': 1234}),
        ],
        'page': 1,
        'totalPages': 1,
      },
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    final count = tester.getRect(find.text('[3]'));
    expect(count.left, lessThan(120), reason: '오른쪽 끝이 아님');
    final cut = find.byWidgetPredicate(
        (w) => w is Text && w.textSpan != null && shownTitle(w).endsWith('…'));
    final room = tester.getRect(cut);
    for (final mark in ['[1234]', '+1233']) {
      final at = tester.getRect(find.text(mark));
      expect(room.contains(at.topLeft) && at.right <= room.right + 1, isTrue,
          reason: mark);
    }
    expect(room.height, lessThan(50), reason: '두 줄');
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('글 목록: 줄 높이는 제목 줄 수로만 달라지고, 한 줄 제목은 그만큼만 차지한다(글자 $scale배)',
        (tester) async {
      phone(tester, size: const Size(360, 4000), textScale: scale);
      final session = await sessionWith({
        'GET /api/v1/boards/free': {
          'categories': [
            {'id': 3, 'name': '질문'}
          ],
        },
        'GET /api/v1/boards/free/articles': {
          'globalNotices': [
            {'boardCode': 'news', 'article': row(90, '전체 공지')}
          ],
          'notices': [row(91, '공지'), row(92, '공지 $long')],
          'rows': [
            row(1, '짧은 글'),
            row(2, long),
            row(3, 'English title only'),
            row(4, '답글', {'depth': 1}),
            row(5, '답글 $long', {'depth': 9}),
            row(6, '비밀글', {'secret': true, 'recommends': 3}),
            row(7, '분류가 있는 글', {'categoryId': 3, 'comments': 1234}),
            row(8, '아이콘이 있는 글', {'authorIcon': '/icon.png'}),
            row(9, '채택된 글'),
          ],
          'badges': {
            '9': {'text': '채택 완료', 'done': true}
          },
          'page': 1,
          'totalPages': 1,
        },
      });
      await show(
          tester,
          ArticleListScreen(
              session: session, board: const BoardItem('free', '자유게시판')));
      expect(find.text('채택 완료'), findsOneWidget);
      final heights = {
        for (final tile in find.byType(ArticleTile).evaluate())
          tile.size!.height.round()
      };
      expect(find.byType(ArticleTile), findsNWidgets(12));
      expect(find.byType(NoticeMark), findsNWidgets(3));
      // 한 줄 제목과 두 줄 제목, 두 가지뿐입니다(표시·분류·아이콘과 무관).
      expect(heights, hasLength(2));
      expect(heights, everyElement(greaterThanOrEqualTo(48)));
      expect(tester.takeException(), isNull);
    });

    testWidgets('게시판 탭: 두 칸의 이름이 누르기 좋게 크고 넘치지 않는다(글자 $scale배)',
        (tester) async {
      phone(tester, size: const Size(320, 2000), textScale: scale);
      final server = FakeServer(title: long);
      await show(
          tester, HomeShell(session: await server.session(), initialTab: 1));
      double height(String board) => tester
          .getSize(find
              .ancestor(of: find.text(board), matching: find.byType(InkWell))
              .first)
          .height;
      expect(height('자유게시판'), height('질문답변'));
      expect(height('질문답변'), greaterThanOrEqualTo(48));
      expect(tester.takeException(), isNull);
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('중고장터: 거래 상태 칸과 판매 기록이 넘치지 않는다(글자 $scale배)', (tester) async {
      phone(tester, size: const Size(320, 1000), textScale: scale);
      await show(
          tester,
          Scaffold(
              body: SkinPanel(
                  api: (await sessionWith({
                    'GET /api/v1/boards/free/articles/7/seller-counts': {
                      'posted': 1234,
                      'sold': 1200,
                      'held': 11,
                      'unsold': 23
                    }
                  }))
                      .api,
                  articlePath: '/api/v1/boards/free/articles/7',
                  skin: const {
                    'trade': {
                      'status': 'SELLING',
                      'seller': true,
                      'counted': true,
                      'rules': ['보류는 글이 그대로 열려 있습니다.']
                    }
                  },
                  manage: false,
                  onChanged: () {})));
      double line(String label) => tester.getCenter(find.text(label)).dy;
      expect(line('판매중'), line('미판매'));
      expect(tester.getCenter(find.byTooltip('판매자의 판매 기록')).dx,
          greaterThan(scale == 1 ? 260 : 0),
          reason: '줄의 오른쪽 끝');
      expect(find.byType(Card), findsNothing, reason: '상자 없이');
      if (scale == 1) {
        expect(tester.getCenter(find.byTooltip('판매자의 판매 기록')).dy, line('판매중'),
            reason: '한 줄에');
      }
      await tester.tap(find.byTooltip('판매자의 판매 기록'));
      await tester.pumpAndSettle();
      final box = tester.getRect(find.textContaining('거래를 보증하지'));
      expect(box.left, greaterThanOrEqualTo(12));
      expect(box.right, lessThanOrEqualTo(308));
      expect(find.text('판매 1234'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('중고장터: 목록·글·댓글에서 아이콘 옆에 닉네임이 보이고 넘치지 않는다(글자 $scale배)',
        (tester) async {
      phone(tester, size: const Size(320, 3000), textScale: scale);
      const name = '아주 긴 닉네임을 쓰는 중고장터의 판매자입니다 정말로';
      Future<Session> board(String skin) => sessionWith({
            'GET /api/v1/boards/free': {'skin': skin},
            'GET /api/v1/boards/free/articles': {
              'rows': [
                row(1, '팝니다', {'author': name, 'authorIcon': '/icon.png'})
              ],
              'page': 1,
              'totalPages': 1,
            },
            'GET /api/v1/boards/free/articles/7': {
              'article': {
                'id': 7,
                'title': '팝니다',
                'content': '본문',
                'author': name,
                'authorKey': 'key7',
                'authorIcon': '/icon.png',
                'writtenAt': '2026-12-27',
                'views': 1,
              },
              'comments': {
                'items': [
                  {
                    'id': 1,
                    'content': '저요',
                    'author': name,
                    'authorKey': 'key7',
                    'authorIcon': '/icon.png',
                    'writtenAt': '2026-12-27',
                  }
                ],
                'count': 1,
              },
            },
          });
      for (final (skin, both) in [('market', true), ('basic', false)]) {
        final session = await board(skin);
        final icons = find.descendant(
            of: find.byType(MemberName), matching: find.byType(Image));
        final names = find.descendant(
            of: find.byWidgetPredicate((w) => w is MemberName && w.besideIcon),
            matching: find.text(name));
        await show(
            tester,
            ArticleListScreen(
                key: UniqueKey(),
                session: session,
                board: const BoardItem('free', '게시판')));
        expect(icons, findsOneWidget);
        expect(names, both ? findsOneWidget : findsNothing);
        await show(
            tester,
            ArticleScreen(
                key: UniqueKey(),
                session: session,
                boardCode: 'free',
                articleId: 7));
        expect(icons, findsNWidgets(2));
        expect(names, both ? findsNWidgets(2) : findsNothing);
        expect(tester.takeException(), isNull);
      }
    });
  }

  for (final scale in [1.0, 2.0]) {
    testWidgets('글 아래 줄: 추천과 이름 칸 다섯이 작은 폰에서도 넘치지 않고 오른쪽 끝에 맞는다(글자 $scale배)',
        (tester) async {
      phone(tester, size: const Size(320, 1200), textScale: scale);
      final session = await sessionWith({
        'GET /api/v1/boards/free': {
          'board': {'secretMode': 'NONE', 'listScope': 'ALL'},
          'permissions': {'write': true, 'reply': true, 'comment': true},
          'postForm': true,
        },
        'GET /api/v1/boards/free/articles/7': {
          'article': {
            'id': 7,
            'title': '제목',
            'content': '본문입니다',
            'author': '가람',
            'writtenAt': '2026-12-27',
            'views': 1,
            'mine': true,
            'canReply': true,
            'canCloseComments': true,
          },
          'own': {'secretAsk': '비밀글로 바꿀까요?'},
          'votes': {
            'recommend': true,
            'disrecommend': true,
            'recommends': 1234,
            'disrecommends': 56,
            'canVote': false,
          },
          'permissions': {'comment': true, 'reply': true},
          'comments': {'items': [], 'count': 0},
        },
      });
      await show(tester,
          ArticleScreen(session: session, boardCode: 'free', articleId: 7));
      final boxes = [
        for (final name in ['삭제', '댓글 닫기', '비밀글로', '답글', '수정'])
          tester.getRect(wordBox(name))
      ];
      expect(boxes.map((r) => r.top).toSet(), hasLength(1), reason: '한 줄');
      expect(boxes.last.right, greaterThan(296), reason: '오른쪽 끝');
      expect(boxes.first.top,
          greaterThan(tester.getRect(find.text('본문입니다')).bottom));
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('네모 칸 버튼: 이름이 보이고 손가락 하나만큼 크며 낭독기가 한 번 읽는다', (tester) async {
    final handle = tester.ensureSemantics();
    phone(tester, size: const Size(320, 600), textScale: 2);
    var pressed = 0;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Wrap(children: [
      for (final name in ['수정', '댓글 닫기', '비밀글로', '비밀글 해제'])
        WordBox(name, onTap: () => pressed++),
      WordBox('댓글', low: true, onTap: () => pressed++),
    ]))));
    expect(find.text('댓글\n닫기'), findsOneWidget);
    expect(find.text('비밀\n글로'), findsOneWidget);
    for (final name in ['수정', '댓글 닫기', '비밀글로', '비밀글 해제', '댓글']) {
      expect(find.bySemanticsLabel(name), findsOneWidget, reason: name);
      await tester.tap(wordBox(name));
    }
    expect(pressed, 5);
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    expect(tester.takeException(), isNull);
    handle.dispose();
  });

  testWidgets('글과 추첨은 점선으로만 나뉜다', (tester) async {
    phone(tester, size: const Size(360, 1200));
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': {
        'article': {
          'id': 7,
          'title': '나눔합니다',
          'content': '본문입니다',
          'author': '가람',
          'writtenAt': '2026-12-27',
          'views': 1,
        },
        'giveaway': {
          'methodLabel': '랜덤',
          'winners': 1,
          'state': 'OPEN',
          'stateLabel': '신청 중',
          'endsAt': '2026-12-31 18:00',
          'canApply': true,
        },
        'comments': {'items': [], 'count': 0},
      },
    });
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    final line = tester.getRect(find.byType(GiveawayLine));
    expect(line.top,
        greaterThanOrEqualTo(tester.getRect(find.text('본문입니다')).bottom));
    expect(line.bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(GiveawayPanel)).top));
    expect(tester.takeException(), isNull);
  });

  testWidgets('첫 화면: 한 탭을 내린 채 다른 탭을 열어도 첫 글이 탭 줄에 가리지 않는다', (tester) async {
    phone(tester);
    await show(tester, HomeShell(session: await FakeServer().session()));
    double top() => tester.getTopLeft(find.byType(FeedRow).first).dy;
    double tabs() => tester.getBottomLeft(find.byType(TabBar)).dy;
    expect(top(), tabs());
    await tester.drag(find.byType(ListView), const Offset(0, -600));
    await tester.pumpAndSettle();
    await tester.tap(find.text('최근'));
    await tester.pumpAndSettle();
    expect(findTitle('글 제목 1').hitTestable(), findsOneWidget);
    expect(top(), tabs());
  });

  testWidgets('목록을 내려도 맨 위 줄의 색이 그대로다', (tester) async {
    phone(tester);
    await show(
        tester,
        ArticleListScreen(
            session: await FakeServer().session(),
            board: const BoardItem('free', '자유게시판')));
    Material bar() => tester.widget<Material>(find
        .descendant(of: find.byType(AppBar), matching: find.byType(Material))
        .first);
    final before = bar();
    await tester.drag(find.byType(ListView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(findTitle('글 제목 1'), findsNothing);
    expect((bar().color, bar().elevation), (before.color, before.elevation));
    expect(bar().color,
        Theme.of(tester.element(find.byType(AppBar))).colorScheme.surface);
  });

  test('사이트 앱의 테마가 맨 위 줄을 따로 정했으면 그대로 쓴다', () {
    final top = JavaboardConfig(
            theme: ThemeData(
                appBarTheme: const AppBarTheme(
                    backgroundColor: Colors.teal, scrolledUnderElevation: 3)))
        .themeOrDefault
        .appBarTheme;
    expect(top.backgroundColor, Colors.teal);
    expect(top.scrolledUnderElevation, 3);
  });

  testWidgets('회원가입: 작은 폰의 큰 글자에서 규칙과 틀린 이유가 넘치지 않는다', (tester) async {
    phone(tester, size: const Size(320, 3000), textScale: 2);
    final reason = '영문·숫자·특수문자를 모두 넣어 8자 이상으로 정하세요. ' * 2;
    final session = await sessionWith({
      'POST /api/v1/auth/register': json({
        'errors': {
          for (final box in ['username', 'password', 'nickname', 'email'])
            box: [reason]
        }
      }, 400)
    }, login: false);
    await show(tester, RegisterScreen(session: session));
    expect(tester.takeException(), isNull);
    for (final (i, text)
        in ['newbie', 'Pass!word1', '새회원', 'new@a.com'].indexed) {
      await tester.enterText(find.byType(TextField).at(i), text);
    }
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('전체 동의'));
    await tester.tap(find.text('가입하기'));
    await tester.pumpAndSettle();
    expect(find.text(reason), findsNWidgets(4));
    expect(tester.takeException(), isNull);
  });

  testWidgets('글 목록의 제목 줄: 아이콘이 다 있어도 360 폭에서 다섯 글자 이름이 안 잘린다', (tester) async {
    // 테스트 글꼴의 한글은 폰보다 넓어(글자 크기의 1배, 폰은 0.92배) 1.2배가 폰의 1.3배와 같습니다.
    phone(tester, size: const Size(360, 640), textScale: 1.2);
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'photoFilter': true,
        'postForm': true,
        'permissions': {'write': true},
      },
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    List<double> icons(List<String> names) =>
        [for (final name in names) tester.getCenter(find.byTooltip(name)).dx];
    void whole() => expect(
        tester
            .renderObject<RenderParagraph>(find.text('자유게시판'))
            .didExceedMaxLines,
        isFalse);
    expect(icons(['내 게시판에서 빼기', '검색', '글쓰기']), [256, 296, 336]);
    whole();
    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    expect(icons(['사진 글만', '공지 숨기기']), [256, 296]);
    whole();
  });

  testWidgets('글 목록의 분류 단추: 작은 폰의 큰 글자에서 넘치지 않고 옆으로 밀린다', (tester) async {
    phone(tester, size: const Size(320, 568), textScale: 2);
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'photoFilter': true,
        'categories': [
          for (var i = 1; i <= 6; i++) {'id': i, 'name': '분류 이름 $i'}
        ],
      },
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('free', '자유게시판')));
    expect(find.text('분류 이름 6').hitTestable(), findsNothing);
    await tester.drag(find.byType(ChoiceChip).first, const Offset(-2000, 0));
    await tester.pumpAndSettle();
    expect(find.text('분류 이름 6').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
