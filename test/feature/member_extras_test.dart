import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/ai_apps_screen.dart';
import 'package:javaboard_app/member/bio_screen.dart';
import 'package:javaboard_app/member/my_profile_screen.dart';
import 'package:javaboard_app/member/member_models.dart';
import 'package:javaboard_app/member/profile_dialog.dart';
import 'package:javaboard_app/photo/auth_image.dart';

import '../support/fake_server.dart';

/// 글 분류, 사진 글만, 사진 원본, 약관, 상담 문의, AI.
void main() {
  const free = BoardItem('free', '자유게시판');
  const boardPath = '/api/v1/boards/free';

  Map<String, dynamic> row(int id, String title, [int? category]) => {
        'id': id,
        'title': title,
        'author': '글쓴이',
        'date': '12-21',
        'categoryId': category,
      };

  testWidgets('웹편집기로 쓴 자기소개는 프로필 창에 꾸민 모양으로 보인다', (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/members/k1/profile': {
        'nickname': '자바보드',
        'parts': [
          {'text': '굵은 소개 하나', 'href': null}
        ],
        'html': '<p><strong>굵은 소개</strong></p><ul><li><p>하나</p></li></ul>',
      },
    });
    await show(
        tester,
        Builder(
            builder: (context) => TextButton(
                onPressed: () => showProfileDialog(context, session.api,
                    const Author(name: '자바보드', key: 'k1')),
                child: const Text('보기'))));
    await tester.tap(find.text('보기'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(find.textContaining('굵은 소개', findRichText: true), findsWidgets);
    expect(find.textContaining('하나', findRichText: true), findsWidgets);
    expect(find.textContaining('굵은 소개 하나', findRichText: true), findsNothing);
  });

  testWidgets('분류 단추를 누르면 그 분류의 글만 다시 받고, 글 제목 앞에 분류가 보인다', (tester) async {
    phone(tester);
    final asked = <String>[];
    await show(
        tester,
        ArticleListScreen(
            board: free,
            session: await sessionWith({
              'GET $boardPath': {
                'board': {},
                'categories': [
                  {'id': 3, 'name': '윈도우'},
                  {'id': 4, 'name': '리눅스'},
                ],
              },
              'GET $boardPath/articles': {
                'rows': [row(1, '분류 있는 글', 3), row(2, '분류 없는 글')],
                'page': 1,
                'totalPages': 1,
              },
            }, asked: asked)));
    expect(find.widgetWithText(ChoiceChip, '전체'), findsOneWidget);
    expect(find.text('윈도우'), findsNWidgets(2), reason: '단추와 글 하나');

    await tester.tap(find.widgetWithText(ChoiceChip, '리눅스'));
    await tester.pumpAndSettle();
    expect(asked.last, '$boardPath/articles?page=1&category=4');
    await tester.tap(find.widgetWithText(ChoiceChip, '전체'));
    await tester.pumpAndSettle();
    expect(asked.last, '$boardPath/articles?page=1');
  });

  testWidgets('사진 글만 아이콘은 켠 게시판에만 있고, 분류와 함께 걸린다', (tester) async {
    phone(tester);
    final asked = <String>[];
    Future<void> open(Map<String, dynamic> board) async => show(
        tester,
        ArticleListScreen(
            key: UniqueKey(),
            board: free,
            session: await sessionWith({
              'GET $boardPath': {'board': {}, ...board},
              'GET $boardPath/articles': {
                'rows': [row(1, '글')],
                'page': 1,
                'totalPages': 1,
              },
            }, asked: asked)));
    Future<void> search() async {
      await tester.tap(find.byTooltip('검색'));
      await tester.pumpAndSettle();
    }

    final photos = find.byTooltip('사진 글만');
    bool on() => tester
        .widget<IconButton>(
            find.widgetWithIcon(IconButton, Icons.photo_outlined))
        .isSelected!;

    await open({});
    await search();
    expect(photos, findsNothing);

    await open({'photoFilter': true});
    expect(photos, findsNothing, reason: '검색을 열어야 보임');
    await search();
    expect(find.byType(ChoiceChip), findsNothing, reason: '분류가 없으면 단추 줄도 없음');
    expect(on(), isFalse);
    await tester.tap(photos);
    await tester.pumpAndSettle();
    expect(on(), isTrue);
    expect(asked.last, '$boardPath/articles?page=1&photos=true');
    await tester.tap(photos);
    await tester.pumpAndSettle();
    expect(asked.last, '$boardPath/articles?page=1');

    await open({
      'photoFilter': true,
      'categories': [
        {'id': 4, 'name': '리눅스'},
      ],
    });
    await search();
    await tester.tap(find.widgetWithText(ChoiceChip, '리눅스'));
    await tester.pumpAndSettle();
    await tester.tap(photos);
    await tester.pumpAndSettle();
    expect(asked.last, '$boardPath/articles?page=1&category=4&photos=true');
  });

  testWidgets('첨부 사진 아래 원본 보기를 누르면 원본을 화면 가득 연다', (tester) async {
    phone(tester);
    final photo = {
      'id': 5,
      'name': '사진.jpg',
      'size': '3MB',
      'imageUrl': '$boardPath/7/files/5/image',
      'originalUrl': '$boardPath/7/files/5/original',
    };
    await show(
        tester,
        ArticleScreen(
            boardCode: 'free',
            articleId: 7,
            session: await sessionWith({
              'GET $boardPath/articles/7': {
                'article': {'id': 7, 'title': '사진 글', 'content': '본문'},
                'attachments': {
                  'images': [photo],
                  'files': [],
                },
              },
            })));
    await tester.tap(find.text('원본 보기'));
    await tester.pumpAndSettle();
    expect(tester.widget<AuthImage>(find.byType(AuthImage)).url,
        '$boardPath/7/files/5/original');
    expect(find.byType(InteractiveViewer), findsOneWidget);
  });

  group('상담 문의', () {
    Map<String, Object?> answers({Object? consent}) => {
          'GET $boardPath': {
            'board': {},
            'skin': 'guest_inquiry',
            'postForm': false,
            'permissions': {'write': true},
          },
          'GET $boardPath/articles': {'rows': [], 'page': 1, 'totalPages': 1},
          'GET $boardPath/contact': {
            'name': '나',
            'contact': 'me@example.com',
            'content': '',
            'consent': consent,
          },
          'POST $boardPath/contact': null,
        };

    testWidgets('회원은 동의하고 문의를 보낸다', (tester) async {
      phone(tester);
      final sent = <String>[];
      await show(
          tester,
          ArticleListScreen(
              board: free,
              session: await sessionWith(
                  answers(consent: {
                    'title': '상담 문의 개인정보 수집·이용 동의',
                    'content': '이름과 연락처를 받습니다.',
                  }),
                  sent: sent)));
      await tester.tap(find.byTooltip('문의'));
      await tester.pumpAndSettle();
      expect(find.text('me@example.com'), findsOneWidget, reason: '처음 값');
      await tester.enterText(find.byType(TextField).first, '견적 문의');
      await tester.enterText(find.byType(TextField).last, '얼마인가요?');

      await tester.tap(find.widgetWithText(FilledButton, '문의'));
      await tester.pumpAndSettle();
      expect(find.textContaining('동의해야'), findsOneWidget);
      expect(sent, isEmpty);

      await tester.tap(find.text('보기'));
      await tester.pumpAndSettle();
      expect(find.text('이름과 연락처를 받습니다.'), findsOneWidget);
      await tester.tap(find.text('닫기'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(Checkbox));
      await tester.pump();
      await tester.tap(find.widgetWithText(FilledButton, '문의'));
      await tester.pumpAndSettle();
      expect(sent, hasLength(1));
      expect(jsonDecode(sent.single.split('/contact ').last), {
        'title': '견적 문의',
        'name': '나',
        'contact': 'me@example.com',
        'content': '얼마인가요?',
        'agreeInquiry': true,
      });
      expect(find.textContaining('문의가 접수되었습니다'), findsOneWidget);
    });

    testWidgets('동의서가 없으면 폼을 열지 않는다', (tester) async {
      phone(tester);
      await show(
          tester,
          ArticleListScreen(
              board: free, session: await sessionWith(answers())));
      await tester.tap(find.byTooltip('문의'));
      await tester.pumpAndSettle();
      expect(find.text('지금은 문의를 받을 수 없습니다.'), findsOneWidget);
      expect(find.widgetWithText(FilledButton, '문의'), findsNothing);
    });

    testWidgets('로그인하지 않으면 로그인과 웹 문의 폼을 안내한다', (tester) async {
      phone(tester);
      await show(
          tester,
          ArticleListScreen(
              board: free,
              session: await sessionWith({
                ...answers(),
                'GET $boardPath/articles': json({'detail': '로그인하세요.'}, 401),
              }, login: false)));
      expect(find.text('로그인'), findsOneWidget);
      expect(find.textContaining('로그인 없이 문의'), findsOneWidget);
      expect(find.byTooltip('문의'), findsNothing);
    });
  });

  group('마이페이지', () {
    final profile = {
      'GET /api/v1/me/profile': {
        'profile': {'nickname': '나'}
      },
      'GET /api/v1/me/bio': json({'detail': '없음'}, 404),
      'GET /api/v1/me/sign-ins': {
        'rows': [
          {'time': '2026-12-22 10:00', 'success': true, 'result': '성공'}
        ],
        'total': 1,
        'page': 1,
        'totalPages': 1,
      },
    };

    testWidgets('사이트가 AI 앱 연결을 닫아 두면 메뉴가 없다', (tester) async {
      phone(tester);
      await show(
          tester,
          MyProfileScreen(
              session: await sessionWith({
            ...profile,
            'GET /api/v1/me/ai': json({'detail': '없음'}, 404),
          })));
      expect(find.text('로그인 기록'), findsOneWidget);
      expect(find.text('AI'), findsNothing);
    });

    testWidgets('사이트가 AI 앱 연결을 열어 두면 메뉴가 보인다', (tester) async {
      phone(tester);
      await show(
          tester,
          MyProfileScreen(
              session: await sessionWith({
            ...profile,
            'GET /api/v1/me/ai': {'hidden': false, 'apps': false},
          })));
      await tester.tap(find.text('AI'));
      await tester.pumpAndSettle();
      expect(find.byType(AiAppsScreen), findsOneWidget);
      expect(find.text('복사'), findsNothing, reason: '회원은 연결할 수 없음');
    });
  });

  testWidgets('AI: 주소를 복사하고, 추가 화면을 열고, 내 글을 숨기고, 연결을 끊는다', (tester) async {
    phone(tester);
    final sent = <String>[];
    Object? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'];
      }
      return null;
    });
    final session = await sessionWith({
      'GET /api/v1/me/ai': {
        'hidden': false,
        'apps': true,
        'memberUrl': 'https://site.example/mcp/member',
        'connected': [
          {
            'id': 9,
            'name': 'Claude',
            'connectedAt': '2026-12-20 09:00',
            'lastUsedAt': '2026-12-22 21:00'
          }
        ],
      },
      'PUT /api/v1/me/ai': null,
      'DELETE /api/v1/me/ai/apps/9': null,
    }, sent: sent);
    await show(tester, AiAppsScreen(api: session.api));

    await tester.tap(find.text('복사'));
    await tester.pumpAndSettle();
    expect(copied, 'https://site.example/mcp/member');

    final opened = openedLinks(tester);
    await tester.tap(find.text('Claude 커넥터'));
    await tester.tap(find.text('ChatGPT 플러그인'));
    await tester.pumpAndSettle();
    expect(opened, [
      'https://claude.ai/customize/connectors',
      'https://chatgpt.com/plugins',
    ]);
    expect(find.text('AI는 내가 볼 수 있는 글을 읽기만 합니다.'), findsOneWidget);
    expect(find.textContaining('읽기와 쓰기'), findsNothing, reason: '쓰기를 닫아 둠');

    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(sent.single, 'PUT /api/v1/me/ai {"hide":true}');
    expect(tester.widget<Switch>(find.byType(Switch)).value, isTrue);

    await tester.tap(find.text('연결 끊기'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('끊기'));
    await tester.pumpAndSettle();
    expect(sent.last, startsWith('DELETE /api/v1/me/ai/apps/9'));
  });

  testWidgets('관리자가 아이콘을 막은 회원에게는 올리기 버튼 대신 안내가 보인다', (tester) async {
    const words = '관리자가 아이콘 사용을 막았습니다.';
    for (final banned in [words, null]) {
      final session = await sessionWith({
        'GET /api/v1/me/icon': {
          'iconUrl': null,
          'height': 20,
          'maxWidth': 80,
          'maxKb': 20480,
          'banned': banned,
        },
      });
      await show(
          tester, BioScreen(key: UniqueKey(), api: session.api, nickname: '나'));
      expect(find.text(words), banned == null ? findsNothing : findsOneWidget);
      expect(
          find.text('아이콘 올리기'), banned == null ? findsOneWidget : findsNothing);
    }
  });

  testWidgets('AI: 사이트가 쓰기를 열면 연결마다 읽기만인지 쓰기도인지 보인다', (tester) async {
    phone(tester);
    Map<String, Object> app(int id, String name, bool write) => {
          'id': id,
          'name': name,
          'connectedAt': '2026-12-20 09:00',
          'lastUsedAt': '2026-12-22 21:00',
          'write': write,
        };
    final session = await sessionWith({
      'GET /api/v1/me/ai': {
        'hidden': false,
        'apps': true,
        'writing': true,
        'memberUrl': 'https://site.example/mcp/member',
        'connected': [app(9, 'Claude', true), app(8, 'ChatGPT', false)],
      },
    });
    await show(tester, AiAppsScreen(api: session.api));
    expect(find.text('2026-12-22 21:00 사용   읽기와 쓰기'), findsOneWidget);
    expect(find.text('2026-12-22 21:00 사용   읽기만'), findsOneWidget);
    expect(find.textContaining('허락할 때 고릅니다.'), findsOneWidget);
  });
}
