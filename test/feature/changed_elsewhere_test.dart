import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/comment_box.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/board/search_screen.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/account_screen.dart';
import 'package:javaboard_app/member/bio_screen.dart';
import 'package:javaboard_app/member/consents_screen.dart';
import 'package:javaboard_app/member/my_activity_screen.dart';
import 'package:javaboard_app/poll/poll_form_screen.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

/// 서버에 저장된 값을 고치는(PUT) 곳과, 앱에 남은 옛 값이 PC에서 그사이 저장한 것을 되돌리지 않는 까닭.
const _savers = {
  'board/article_list_screen.dart': '한 줄을 다시 받아 엶',
  'board/article_screen.dart': '댓글을 다시 받아 엶. 스크랩은 누른 것만 보냄',
  'board/favorite_boards.dart': '누른 별 하나만 보냄. 순서는 서버가 지금 있는 게시판끼리만 바꿈',
  'board/skin_panel.dart': '고른 거래 상태 하나만 보냄',
  'board/vote_buttons.dart': '누른 추천 하나만 보냄',
  'editor/article_write_screen.dart': '글 화면이 글을 다시 받아 엶',
  'member/account_screen.dart': '저장하기 전에 다시 받아, 고치지 않은 칸은 지금 값으로 보냄',
  'member/ai_apps_screen.dart': '누른 스위치 하나만 보냄',
  'member/bio_screen.dart': '저장하기 전에 다시 받아, 고치지 않은 칸은 지금 값으로 보냄',
  'member/consents_screen.dart': '열 때의 값도 보내, 서버가 바꾼 항목만 저장함',
  'member/username_screen.dart': '한 번만 바꿀 수 있음',
  'poll/poll_form_screen.dart': '받은 표시(shown)도 보내, 그사이 바뀌었으면 서버가 거절함',
  'giveaway/giveaway_form_screen.dart': '받은 표시(shown)도 보내, 그사이 바뀌었으면 서버가 거절함',
  'notification/notification_settings_screen.dart': '누른 종류 하나만 보냄',
  'notification/push_alerts.dart': '누른 스위치 하나만 보냄',
  'minigame/vote_screen.dart': '아직 걸리지 않은 내 vs의 두 칸뿐이고, 칸마다 보이는 대로 저장함',
};

/// PC에서 바꾼 뒤 앱에서 고치기: 앱에 남은 옛 값이 PC에서 그사이 저장한 것을 되돌리지 않습니다. 앱에서 고친 글은
/// 이미 받아 둔 목록에서도 새 글로 보입니다.
void main() {
  late List<String> asked;
  late List<String> sent;

  /// 서버의 지금 답. 시험 가운데 바꾸면 PC에서 바꾼 것입니다.
  late Map<String, Object?> server;

  setUp(() {
    asked = [];
    sent = [];
    server = {};
  });

  Future<Session> signIn() => sessionWith(server, asked: asked, sent: sent);

  /// 마지막으로 보낸 본문.
  Object? saved() => jsonDecode(sent.last.substring(sent.last.indexOf('{')));

  /// 내가 쓴 7번 글과, [comment]를 주면 거기에 단 내 4번 댓글.
  const post = 'GET /api/v1/boards/free/articles/7';

  Map<String, dynamic> article(
          {String title = '옛 제목', String content = '옛 내용', String? comment}) =>
      {
        'article': {
          'id': 7,
          'title': title,
          'content': content,
          'author': '나',
          'writtenAt': '2026-12-26 10:00',
          'mine': true,
        },
        'permissions': {'comment': true, 'reply': true},
        'comments': {
          'items': [
            if (comment != null)
              {
                'id': 4,
                'author': '나',
                'writtenAt': '12-26 10:00',
                'content': comment,
                'mine': true,
              }
          ],
          'count': comment == null ? 0 : 1,
          'pages': {'current': 1, 'total': 1},
        },
      };

  Future<void> tap(WidgetTester tester, Finder button) async {
    await tester.tap(button);
    await tester.pumpAndSettle();
  }

  test('서버에 저장된 값을 고치는 곳을 새로 만들면 위 목록에 까닭과 함께 적는다', () {
    final files = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.readAsStringSync().contains(RegExp(r"\.put\(|'PUT'")))
          file.path.replaceAll(r'\', '/').substring('lib/'.length)
    ]..remove('api/api_client.dart');
    expect(files.toSet(), _savers.keys.toSet());
  });

  group('선택 동의', () {
    const profile = 'GET /api/v1/me/profile';
    const save = 'PUT /api/v1/me/consents';

    Map<String, dynamic> consents(
            {bool marketing = false, String? by, bool thirdParty = false}) =>
        {
          'consents': [
            {
              'document': {'id': 'marketing', 'title': '마케팅 정보 수신 동의'},
              'agreed': marketing,
              'channels': [
                for (final (id, label) in const [
                  ('notification', '알림'),
                  ('message', '쪽지'),
                ])
                  {'id': id, 'label': label, 'chosen': id == by}
              ],
            },
            {
              'document': {'id': 'third_party', 'title': '제3자 제공 동의'},
              'agreed': thirdParty,
            },
          ],
        };

    Finder box(String title) =>
        find.widgetWithText(CheckboxListTile, '(선택) $title에 동의합니다');
    final marketing = box('마케팅 정보 수신 동의');
    final thirdParty = box('제3자 제공 동의');
    bool on(WidgetTester tester, Finder box) =>
        tester.widget<CheckboxListTile>(box).value!;

    /// 마이페이지 화면이 앞서 받아 둔 값(마케팅을 알림으로 받음)으로 엽니다.
    Future<void> open(WidgetTester tester) async {
      phone(tester);
      await show(
          tester,
          ConsentsScreen(
              session: await signIn(),
              consents: MyConsent.listFrom(
                  consents(marketing: true, by: 'notification'))));
    }

    testWidgets('PC에서 철회한 동의는 열 때부터 꺼져 있고, 다른 동의를 켜 저장해도 되살아나지 않는다',
        (tester) async {
      server = {profile: consents(), save: consents(thirdParty: true)};
      await open(tester);
      expect(on(tester, marketing), isFalse);

      await tap(tester, thirdParty);
      await tap(tester, find.text('저장'));
      expect(saved(), {
        'agreed': ['third_party'],
        'channels': isEmpty,
        'agreedBefore': isEmpty,
        'channelsBefore': isEmpty,
      });
    });

    testWidgets('다른 앱에 갔다 오면 지금 값이 보이고, 여기에서 바꾸던 항목은 그대로다', (tester) async {
      server = {profile: consents(marketing: true, by: 'notification')};
      await open(tester);
      await tap(tester, thirdParty);
      await leaveApp(tester);
      server[profile] = consents();
      await comeBack(tester);
      expect(on(tester, marketing), isFalse);
      expect(on(tester, thirdParty), isTrue);
      expect(
          tester.widgetList<FilterChip>(find.byType(FilterChip)),
          everyElement(
              isA<FilterChip>().having((c) => c.selected, '고름', false)));
    });

    testWidgets('지금 값을 받지 못해도 열 때의 값을 함께 보내, 바꾼 항목만 저장하게 한다', (tester) async {
      server = {
        profile: json({'detail': '잠시 뒤에'}, 503),
        save: consents(thirdParty: true),
      };
      await open(tester);
      await tap(tester, thirdParty);
      await tap(tester, find.text('저장'));
      expect(saved(), {
        'agreed': ['marketing', 'third_party'],
        'channels': ['notification'],
        'agreedBefore': ['marketing'],
        'channelsBefore': ['notification'],
      });
      // 저장한 뒤에는 서버가 답한 값(마케팅은 PC에서 철회한 그대로)입니다.
      expect(on(tester, marketing), isFalse);
      expect(on(tester, thirdParty), isTrue);
    });
  });

  group('글과 댓글', () {
    Future<void> open(WidgetTester tester) async {
      phone(tester);
      await show(
          tester,
          ArticleScreen(
              session: await signIn(), boardCode: 'free', articleId: 7));
    }

    Future<void> edit(WidgetTester tester) => tap(tester, wordBox('수정'));

    Future<void> editComment(WidgetTester tester) async {
      await tap(tester, find.byTooltip('댓글 메뉴'));
      await tap(tester, find.widgetWithText(PopupMenuItem<String>, '수정'));
    }

    testWidgets('글 수정은 PC에서 그사이 고친 글로 열린다', (tester) async {
      server = {post: article()};
      await open(tester);
      server[post] = article(title: 'PC에서 고친 제목', content: 'PC에서 고친 내용');
      await edit(tester);
      expect(find.byType(ArticleWriteScreen), findsOneWidget);
      expect(find.widgetWithText(TextField, 'PC에서 고친 제목'), findsOneWidget);
      expect(find.widgetWithText(TextField, 'PC에서 고친 내용'), findsOneWidget);
    });

    testWidgets('지금 글을 받지 못하면 옛 글로 열지 않고 까닭을 알린다', (tester) async {
      server = {post: article(comment: '옛 댓글')};
      await open(tester);
      server[post] = json({'detail': '잠시 뒤에 다시 해 주세요.'}, 503);
      for (final press in [edit, editComment]) {
        await press(tester);
        expect(find.byType(ArticleWriteScreen), findsNothing);
        expect(find.text('댓글 수정'), findsNothing);
        expect(find.text('잠시 뒤에 다시 해 주세요.'), findsOneWidget);
        expect(find.text('옛 내용'), findsOneWidget);
      }
    });

    testWidgets('댓글 수정은 PC에서 그사이 고친 댓글로 열린다', (tester) async {
      server = {
        post: article(comment: '옛 댓글'),
        'PUT /api/v1/boards/free/articles/7/comments/4': null,
      };
      await open(tester);
      server[post] = article(comment: 'PC에서 고친 댓글');
      await editComment(tester);
      expect(find.widgetWithText(TextField, 'PC에서 고친 댓글'), findsOneWidget);

      await tester.enterText(find.byType(TextField), 'PC에서 고친 댓글, 앱에서 더함');
      await tester.pump();
      await tap(
          tester,
          find.descendant(
              of: find.byType(CommentBox), matching: find.byTooltip('수정')));
      expect(saved(), containsPair('content', 'PC에서 고친 댓글, 앱에서 더함'));
    });

    testWidgets('PC에서 그사이 삭제한 댓글은 열지 않고 알린다', (tester) async {
      server = {post: article(comment: '옛 댓글')};
      await open(tester);
      server[post] = article();
      await editComment(tester);
      expect(find.text('삭제된 댓글입니다.'), findsOneWidget);
      expect(find.text('댓글 수정'), findsNothing);
      expect(find.text('옛 댓글'), findsNothing);
    });
  });

  group('계정 정보', () {
    const profile = 'GET /api/v1/me/profile';
    const signature = 'GET /api/v1/me/signature';
    final nickname = find.byType(TextField).first;

    Map<String, dynamic> member(
            {String nickname = '나', String email = 'old@a.com'}) =>
        {
          'profile': {
            'username': 'me',
            'nickname': nickname,
            'email': email,
            'joinedAt': '2026-12-01',
            'hasPassword': true,
          },
          'social': <Object>[],
        };

    Future<void> open(WidgetTester tester) async {
      phone(tester, size: const Size(390, 2400));
      await show(tester, AccountScreen(session: await signIn()));
    }

    testWidgets('닉네임만 고쳐 저장하면, PC에서 그사이 바꾼 이메일은 그대로다', (tester) async {
      server = {
        profile: member(),
        signature: json(null, 404),
        'PUT /api/v1/me/profile': {
          'profile': member(nickname: '새이름', email: 'new@a.com')
        },
      };
      await open(tester);
      server[profile] = member(email: 'new@a.com');
      await tester.enterText(nickname, '새이름');
      await tap(tester, find.widgetWithText(FilledButton, '저장'));
      expect(saved(), {'nickname': '새이름', 'email': 'new@a.com'});
      expect(find.widgetWithText(TextField, 'new@a.com'), findsOneWidget);
    });

    testWidgets('다른 앱에 갔다 오면 지금 값이 보이고, 고치던 칸은 그대로다', (tester) async {
      server = {
        profile: member(),
        signature: {'signature': '옛 서명', 'maxLength': 100},
      };
      await open(tester);
      await tester.enterText(nickname, '고치던이름');
      await leaveApp(tester);
      server[profile] = member(nickname: 'PC이름', email: 'new@a.com');
      server[signature] = {'signature': 'PC에서 고친 서명', 'maxLength': 100};
      await comeBack(tester);
      for (final text in ['고치던이름', 'new@a.com', 'PC에서 고친 서명']) {
        expect(find.widgetWithText(TextField, text), findsOneWidget);
      }
    });

    testWidgets('돌아올 때 물은 옛 답이 저장한 뒤에 늦게 와도, 저장한 값이 그대로 보인다', (tester) async {
      const old = {'signature': '옛 서명', 'maxLength': 100};
      server = {
        profile: member(),
        signature: old,
        'PUT /api/v1/me/profile': {'profile': member(nickname: '새이름')},
        'PUT /api/v1/me/signature': null,
      };
      await open(tester);
      final late = Completer<void>();
      server[profile] = late.future.then((_) => member());
      server[signature] = late.future.then((_) => old);
      await leaveApp(tester);
      await comeBack(tester);

      server[profile] = member();
      await tester.enterText(nickname, '새이름');
      await tap(tester, find.widgetWithText(FilledButton, '저장'));
      await tester.enterText(find.widgetWithText(TextField, '옛 서명'), '새 서명');
      await tap(tester, find.text('서명 저장'));
      late.complete();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '새이름'), findsOneWidget);
      expect(find.widgetWithText(TextField, '새 서명'), findsOneWidget);
    });
  });

  group('자기소개', () {
    const bio = '/api/v1/me/bio';

    Map<String, dynamic> now(String content, {required bool open}) =>
        {'content': content, 'open': open, 'maxLength': 200};

    Future<void> open(WidgetTester tester) async {
      phone(tester);
      server['GET $bio'] = now('옛 소개', open: true);
      final session = await signIn();
      await show(tester, BioScreen(api: session.api, nickname: '나'));
    }

    testWidgets('글만 고쳐 저장하면, PC에서 그사이 비공개로 바꾼 것은 그대로다', (tester) async {
      await open(tester);
      server['GET $bio'] = now('옛 소개', open: false);
      server['PUT $bio'] = now('새 소개', open: false);
      await tester.enterText(find.byType(TextField), '새 소개');
      await tap(tester, find.text('자기소개 저장'));
      expect(saved(), {'content': '새 소개', 'open': false});
    });

    testWidgets('비공개로만 바꿔 저장하면, PC에서 그사이 고친 글은 그대로다', (tester) async {
      await open(tester);
      server['GET $bio'] = now('PC에서 고친 소개', open: true);
      server['PUT $bio'] = now('PC에서 고친 소개', open: false);
      await tap(tester, find.byType(SwitchListTile));
      await tap(tester, find.text('자기소개 저장'));
      expect(saved(), {'content': 'PC에서 고친 소개', 'open': false});
      expect(find.widgetWithText(TextField, 'PC에서 고친 소개'), findsOneWidget);
    });

    testWidgets('웹편집기로 쓴 글은 고쳐 저장할 때만 꾸밈이 없어진다고 묻는다', (tester) async {
      await open(tester);
      final rich = {...now('옛 소개', open: true), 'rich': true};
      server['GET $bio'] = rich;
      server['PUT $bio'] = {...rich, 'open': false};
      await tap(tester, find.byType(SwitchListTile));
      await tap(tester, find.text('자기소개 저장'));
      expect(saved(), {'content': '옛 소개', 'open': false});

      server['GET $bio'] = {...rich, 'open': false};
      server['PUT $bio'] = now('새 소개', open: false);
      await tester.enterText(find.byType(TextField), '새 소개');
      await tap(tester, find.text('자기소개 저장'));
      expect(find.textContaining('꾸밈이 없어집니다'), findsOneWidget);
      await tap(tester, find.text('취소'));
      expect(saved(), {'content': '옛 소개', 'open': false}, reason: '아직 보내지 않음');
      expect(find.widgetWithText(TextField, '새 소개'), findsOneWidget);

      await tap(tester, find.text('자기소개 저장'));
      await tap(tester, find.widgetWithText(FilledButton, '저장'));
      expect(saved(), {'content': '새 소개', 'open': false});
    });

    testWidgets('돌아올 때 물은 옛 답이 저장한 뒤에 늦게 와도, 저장한 글이 그대로 보인다', (tester) async {
      await open(tester);
      final late = Completer<void>();
      server['GET $bio'] = late.future.then((_) => now('옛 소개', open: true));
      await leaveApp(tester);
      await comeBack(tester);

      server['GET $bio'] = now('옛 소개', open: true);
      server['PUT $bio'] = now('새 소개', open: true);
      await tester.enterText(find.byType(TextField), '새 소개');
      await tap(tester, find.text('자기소개 저장'));
      late.complete();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, '새 소개'), findsOneWidget);
    });
  });

  testWidgets('투표 수정: 받은 표시를 함께 보내고, 서버가 그사이 바뀌었다고 하면 까닭을 보인다', (tester) async {
    phone(tester, size: const Size(390, 2400));
    server = {
      'GET /a/7/poll/form': {
        'locked': false,
        'form': {
          'title': '점심은?',
          'startsAt': '',
          'endsAt': '2030-01-02T18:30',
          'options': ['김밥', '국수'],
          'multiple': false,
          'maxChoices': null,
          'resultVisibility': 'ALWAYS',
          'shown': '받은 표시',
        },
      },
      'PUT /a/7/poll': json({'detail': '그사이 이 투표가 바뀌었습니다.'}, 409),
    };
    final api = (await signIn()).api;
    await show(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => PollFormScreen.edit(context, api, '/a/7'),
                child: const Text('열기'))));
    await tap(tester, find.text('열기'));
    await tap(tester, find.text('수정'));
    expect(saved(), containsPair('shown', '받은 표시'));
    expect(find.text('그사이 이 투표가 바뀌었습니다.'), findsOneWidget);
  });

  testWidgets('한 줄 수정은 PC에서 그사이 고친 글로 열리고, 저장하면 목록을 다시 묻지 않고 그 줄만 바뀐다',
      (tester) async {
    phone(tester);
    const board = '/api/v1/boards/memo';
    server = {
      'GET $board': {
        'board': {'secretMode': 'NONE', 'listScope': 'ALL'},
        'permissions': {'write': true},
        'postForm': true,
        'skin': 'oneline',
      },
      'GET $board/articles': {
        'rows': [
          {'id': 31, 'title': '옛 한 줄', 'author': '나', 'mine': true}
        ],
        'page': 1,
        'totalPages': 1,
      },
      'GET $board/articles/31': {
        'article': {'id': 31, 'title': 'PC에서 고친 한 줄', 'mine': true}
      },
      'PUT $board/lines/31': null,
    };
    await show(
        tester,
        ArticleListScreen(
            session: await signIn(), board: const BoardItem('memo', '한 줄')));
    asked.clear();
    await tap(tester, find.byTooltip('내 글'));
    await tap(tester, find.text('수정'));
    final line = find.descendant(
        of: find.byType(AlertDialog), matching: find.byType(TextField));
    expect(tester.widget<TextField>(line).controller!.text, 'PC에서 고친 한 줄');

    await tester.enterText(line, '앱에서 고친 한 줄');
    await tap(tester, find.widgetWithText(FilledButton, '저장'));
    expect(saved(), {'text': '앱에서 고친 한 줄'});
    expect(find.text('앱에서 고친 한 줄'), findsOneWidget);
    expect(asked, ['$board/articles/31']);
  });

  group('앱에서 고친 것은 받아 둔 목록에서도 다시 묻지 않고 바뀐다', () {
    /// [address]에서 받은 [list]의 [row]를 눌러 열고, 고치고([edit]), 돌아옵니다.
    Future<void> through(WidgetTester tester, Widget Function(Session) list,
        String address, String row, Future<void> Function() edit) async {
      phone(tester);
      await show(tester, list(await signIn()));
      expect(asked, contains(startsWith(address)));
      asked.clear();
      await tap(tester, findTitle(row).first);
      await edit();
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.byType(ArticleScreen), findsNothing);
      expect(findTitle(row), findsNothing);
      expect(asked, isNot(contains(startsWith(address))));
    }

    Future<void> rename(WidgetTester tester, Widget Function(Session) list,
        String address, String row,
        {required int id}) async {
      server['PUT /api/v1/boards/free/articles/$id'] = null;
      await through(tester, list, address, row, () async {
        await tap(tester, wordBox('수정'));
        await tester.enterText(find.byType(TextField).first, '새 제목');
        await tap(tester, find.widgetWithText(FilledButton, '수정'));
      });
      expect(findTitle('새 제목'), findsWidgets);
    }

    testWidgets('게시판 글 목록', (tester) async {
      await rename(
          tester,
          (session) => ArticleListScreen(
              session: session, board: const BoardItem('free', '자유게시판')),
          '/api/v1/boards/free/articles?',
          '글 제목 3',
          id: 3);
    });

    testWidgets('첫 화면', (tester) async {
      await rename(tester, (session) => HomeShell(session: session),
          '/api/v1/home', '글 제목 1',
          id: 1);
    });

    testWidgets('내 글', (tester) async {
      await rename(tester, (session) => MyActivityScreen(session: session),
          '/api/v1/me/articles', '글 제목',
          id: 7);
    });

    testWidgets('검색 결과', (tester) async {
      server['GET /api/v1/search'] = {
        'results': [
          {
            'id': 7,
            'boardCode': 'free',
            'boardName': '자유게시판',
            'title': [
              {'text': '찾은 ', 'match': true},
              {'text': '글', 'match': false},
            ],
          }
        ],
        'total': 1,
        'page': 1,
        'totalPages': 1,
      };
      await rename(
          tester,
          (session) => SearchScreen(session: session, query: '찾은'),
          '/api/v1/search',
          '찾은 글',
          id: 7);
    });

    testWidgets('첫 화면의 댓글 수', (tester) async {
      phone(tester);
      await show(tester, HomeShell(session: await signIn()));
      final row = find.ancestor(
          of: findTitle('글 제목 1'), matching: find.byType(ArticleTile));
      Finder count(int n) =>
          find.descendant(of: row, matching: find.text('[$n]'));
      expect(count(12), findsOneWidget);
      asked.clear();
      await tap(tester, findTitle('글 제목 1').first);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(count(12), findsNothing);
      expect(count(3), findsOneWidget);
      expect(asked, isNot(contains('/api/v1/home')));
    });

    testWidgets('내 댓글', (tester) async {
      server = {
        'GET /api/v1/me/comments': {
          'rows': [
            {
              'boardCode': 'free',
              'boardName': '자유게시판',
              'articleId': 7,
              'commentId': 4,
              'title': '옛 제목',
              'text': '옛 댓글',
              'date': '12-26',
            }
          ],
          'page': 1,
          'totalPages': 1,
        },
        post: article(comment: '옛 댓글'),
        'PUT /api/v1/boards/free/articles/7/comments/4': null,
      };
      await through(
          tester,
          (session) => MyActivityScreen(session: session, initial: 1),
          '/api/v1/me/comments',
          '옛 댓글', () async {
        await tap(tester, find.byTooltip('댓글 메뉴'));
        await tap(tester, find.widgetWithText(PopupMenuItem<String>, '수정'));
        await tester.enterText(find.byType(TextField), '새 댓글');
        await tester.pump();
        await tap(
            tester,
            find.descendant(
                of: find.byType(CommentBox), matching: find.byTooltip('수정')));
      });
      expect(find.text('새 댓글'), findsOneWidget);
    });
  });
}
