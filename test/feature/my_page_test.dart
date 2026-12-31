import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/home/home_shell.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/member/account_screen.dart';
import 'package:javaboard_app/member/ai_apps_screen.dart';
import 'package:javaboard_app/member/blocks_screen.dart';
import 'package:javaboard_app/member/my_activity_screen.dart';
import 'package:javaboard_app/member/my_profile_screen.dart';
import 'package:javaboard_app/point/points_screen.dart';
import 'package:javaboard_app/point/rankings_screen.dart';
import 'package:javaboard_app/report/my_reports_screen.dart';

import '../support/fake_server.dart';

/// 마이페이지와 거기서 여는 화면들: 한 화면 메뉴, 접어 둔 검색, 순위 탭, 짧은 시각.
void main() {
  testWidgets('마이페이지: 메뉴가 모두 스크롤 없이 한 화면에 보인다', (tester) async {
    phone(tester);
    final session = await sessionWith({
      'GET /api/v1/app': {
        'termsUrl': '/legal/terms',
        'privacyUrl': '/legal/privacy'
      },
    });
    await show(tester, HomeShell(session: session, initialTab: 4));
    final list = find.descendant(
        of: find.byType(MyProfileScreen), matching: find.byType(Scrollable));
    expect(tester.state<ScrollableState>(list).position.maxScrollExtent, 0);
    for (final menu in [
      '내 글·댓글·스크랩',
      '포인트',
      '회원순위',
      '계정 정보',
      '자기소개·아이콘',
      '로그인 기록',
      'AI',
      '차단',
      '신고',
      '선택 동의',
      '이용약관',
      '개인정보처리방침',
    ]) {
      expect(find.text(menu).hitTestable(), findsOneWidget, reason: menu);
    }
  });

  testWidgets('마이페이지: 받지 못했으면 탭을 다시 열 때 받고, 받은 메뉴는 끊겨도 그대로 둔다', (tester) async {
    phone(tester);
    const path = 'GET /api/v1/me/profile';
    final answers = <String, Object?>{
      path: json({'detail': '잠시 뒤에'}, 503)
    };
    await show(
        tester, HomeShell(session: await sessionWith(answers), initialTab: 4));
    expect(find.text('잠시 뒤에'), findsOneWidget);
    expect(find.text('계정 정보'), findsNothing);

    final broken = answers.remove(path);
    await tester.tap(find.byTooltip('게시판'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('마이페이지'));
    await tester.pumpAndSettle();
    expect(find.text('잠시 뒤에'), findsNothing);

    answers[path] = broken;
    await tester.tap(find.text('회원순위'));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('계정 정보'), findsOneWidget);
  });

  testWidgets('내 활동: 스크랩에서만 돋보기로 검색을 펴고, 닫으면 다시 모두 보인다', (tester) async {
    phone(tester);
    final asked = <String>[];
    await show(
        tester, MyActivityScreen(session: await sessionWith({}, asked: asked)));
    expect(find.byTooltip('검색'), findsNothing);
    await tester.tap(find.text('스크랩'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.byTooltip('검색'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '제목');
    await tester.tap(find.byTooltip('찾기'));
    await tester.pumpAndSettle();
    expect(asked.last,
        '/api/v1/me/scraps?page=1&q=${Uri.encodeQueryComponent('제목')}');
    await tester.tap(find.byTooltip('검색 닫기'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/me/scraps?page=1');
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('내 글: 거래 상태를 보이고 게시판과 상태로 거른다. 끝난 글은 끌어 올린다', (tester) async {
    phone(tester);
    final asked = <String>[];
    Map<String, Object?> row(int id, String title, String tone, String text,
            {bool relist = false}) =>
        {
          'articleId': id,
          'boardCode': 'market',
          'boardName': '중고장터',
          'title': title,
          'writtenAt': '12-26',
          'state': {'text': text, 'tone': tone},
          'relist': relist,
        };
    final session = await sessionWith({
      'GET /api/v1/me/articles': (http.Request req) => {
            'rows': [
              row(1, '서버 팝니다', 'OPEN', '판매중'),
              row(2, '메모리 팝니다', 'OVER', '완료', relist: true),
            ],
            'page': 1,
            'totalPages': 1,
            'tabs': [
              {'boardId': 7, 'name': '중고장터', 'count': 2}
            ],
            'states': [
              if (req.url.queryParameters['board'] == '7') ...[
                {'key': 'SELLING', 'label': '판매중', 'count': 1},
                {'key': 'OVER', 'label': '끝남', 'count': 1},
              ]
            ],
          },
      'GET /api/v1/boards/market/articles/2/relist':
          json({'message': '이미 끌어 올린 글입니다.'}, 409),
    }, asked: asked);
    await show(tester, MyActivityScreen(session: session));
    expect(find.text('판매중'), findsOneWidget);
    expect(find.text('끌어 올리기'), findsOneWidget);

    await tester.tap(find.text('중고장터 2'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('끝남 1'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/me/articles?page=1&board=7&state=OVER');
    await tester.tap(find.text('전체'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/me/articles?page=1');
    expect(find.text('끝남 1'), findsNothing);

    await tester.tap(find.text('끌어 올리기'));
    await tester.pumpAndSettle();
    expect(find.text('이미 끌어 올린 글입니다.'), findsOneWidget);
    expect(find.byType(MyActivityScreen), findsOneWidget);
  });

  testWidgets('스크랩은 지우기 전에 한 번 묻는다', (tester) async {
    phone(tester);
    final sent = <String>[];
    await show(
        tester,
        MyActivityScreen(
            initial: 2,
            session: await sessionWith({
              'DELETE /api/v1/me/scraps/1': http.Response('', 204),
            }, sent: sent)));
    await tester.tap(find.byTooltip('삭제').first);
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.tap(find.text('취소'));
    await tester.pumpAndSettle();
    expect(sent, isEmpty);
    await tester.tap(find.byTooltip('삭제').first);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, '삭제'));
    await tester.pumpAndSettle();
    expect(sent.single, startsWith('DELETE /api/v1/'));
  });

  testWidgets('내 댓글을 누르면 그 댓글 자리가 열린다', (tester) async {
    phone(tester);
    await show(
        tester,
        MyActivityScreen(
            initial: 1,
            session: await sessionWith({}, server: FakeServer(comments: 40))));
    await tester.tap(find.text('댓글 내용'));
    await tester.pumpAndSettle();
    expect(
        tester.widget<ArticleScreen>(find.byType(ArticleScreen)).commentId, 3);
    expect(find.text('댓글 내용 3').hitTestable(), findsOneWidget);
  });

  testWidgets('회원순위: 포인트·게시글·댓글을 탭으로 나누고, 내 줄만 옅은 바탕, 기간을 바꿔도 탭은 그대로',
      (tester) async {
    phone(tester);
    final asked = <String>[];
    await show(
        tester, RankingsScreen(session: await sessionWith({}, asked: asked)));
    Color? tone(String name) => tester
        .widget<Container>(find
            .ancestor(of: find.text(name), matching: find.byType(Container))
            .first)
        .color;
    expect(find.text('12월 14일 ~ 12월 20일'), findsOneWidget);
    expect(find.text('12,000점'), findsOneWidget);
    expect(tone('나'), ArticleTile.faintTone(tester.element(find.text('나'))));
    expect(tone('영희'), isNull);

    await tester.tap(find.text('댓글'));
    await tester.pumpAndSettle();
    expect(find.text('12,000점'), findsNothing);
    expect(find.text('12,000개'), findsOneWidget);
    await tester.tap(find.text('지난달'));
    await tester.pumpAndSettle();
    expect(asked.last, '/api/v1/rankings?period=month');
    expect(find.text('12,000개'), findsOneWidget);
  });

  testWidgets('차단한 회원: 목록이 규칙과 입력 칸보다 위에 있다', (tester) async {
    phone(tester);
    await show(tester, BlocksScreen(session: await FakeServer().session()));
    expect(tester.getTopLeft(find.text('차단 풀기')).dy,
        lessThan(tester.getTopLeft(find.text('새로 차단')).dy));
    expect(find.text('차단 규칙'), findsOneWidget);
    expect(find.text('차단하기'), findsOneWidget);
  });

  testWidgets('시각은 분까지만 보인다', (tester) async {
    phone(tester);
    const at = '2026-12-21 10:00:27';
    for (final (screen, path, answer)
        in <(Widget Function(Session), String, Map<String, Object?>)>[
      (
        (s) => MyReportsScreen(session: s),
        '/api/v1/me/reports',
        {
          'rows': [
            {'kind': '댓글', 'summary': '광고', 'reason': '광고', 'time': at}
          ]
        }
      ),
      (
        (s) => AiAppsScreen(api: s.api),
        '/api/v1/me/ai',
        {
          'apps': true,
          'connected': [
            {'id': 9, 'name': 'Claude', 'connectedAt': at, 'lastUsedAt': at}
          ]
        }
      ),
      (
        (s) => AccountScreen(session: s),
        '/api/v1/me/profile',
        {
          'profile': {'nickname': '나', 'username': 'me', 'joinedAt': at}
        }
      ),
    ]) {
      await show(tester, screen(await sessionWith({'GET $path': answer})));
      expect(find.textContaining('2026-12-21 10:00'), findsOneWidget,
          reason: path);
      expect(find.textContaining(':27'), findsNothing, reason: path);
    }
  });

  testWidgets('포인트 내역에는 날짜만 보인다', (tester) async {
    phone(tester);
    await show(
        tester,
        PointsScreen(
            session: await sessionWith({
          'GET /api/v1/me/points': {
            'rows': [
              {
                'description': '출석체크',
                'time': '2026-12-21 10:00:27',
                'delta': 10
              }
            ]
          }
        })));
    expect(find.text('2026-12-21'), findsOneWidget);
  });
}
