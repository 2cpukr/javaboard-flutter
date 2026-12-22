import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:javaboard_app/api/token_store.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/screens/article_list_screen.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/screens/article_write_screen.dart';
import 'package:javaboard_app/screens/message_screen.dart';
import 'package:javaboard_app/widgets/auth_image.dart';
import 'package:javaboard_app/widgets/feed_row.dart';
import 'package:javaboard_app/widgets/gallery_card.dart';

import '../support/fake_server.dart';

/// 갤러리 목록, 게시판 안내문, 글쓰기 양식, 쪽지 신고.
void main() {
  /// [answers]에 있는 "METHOD 경로"에는 그 값을, 나머지는 [FakeServer]의 답을 주는 세션.
  /// 바꾸는 요청은 [sent]에 "METHOD 경로 본문"으로 남깁니다.
  Future<Session> session(Map<String, Object?> answers,
      {List<String>? sent}) async {
    final fake = FakeServer();
    final session = Session(ApiClient(
        baseUrl: 'http://server',
        tokens: MemoryTokenStore(),
        client: MockClient((http.Request req) async {
          if (req.method != 'GET' && !req.url.path.contains('/auth/')) {
            sent?.add('${req.method} ${req.url.path} ${req.body}');
          }
          final key = '${req.method} ${req.url.path}';
          return answers.containsKey(key)
              ? json(answers[key])
              : fake.handle(req);
        })));
    await session.loadAppInfo();
    await session.login('me', 'pw');
    return session;
  }

  const free = BoardItem('free', '자유게시판');

  testWidgets('갤러리 게시판은 공지만 줄로, 글은 사진 카드로 보인다', (tester) async {
    phone(tester);
    Map<String, dynamic> row(int id, String title) =>
        {'id': id, 'title': title, 'author': '글쓴이', 'date': '12-21'};
    await show(
        tester,
        ArticleListScreen(
            board: free,
            session: await session({
              'GET /api/v1/boards/free': {'board': {}, 'skin': 'gallery'},
              'GET /api/v1/boards/free/articles': {
                'notices': [row(1, '공지글')],
                'rows': [row(2, '사진 있는 글'), row(3, '사진 없는 글'), row(4, '셋째 글')],
                'pictures': {'2': '/api/v1/boards/free/2/files/5/image'},
                'page': 1,
                'totalPages': 1,
              },
            })));
    expect(find.byType(ArticleTile), findsOneWidget);
    expect(find.byType(GalleryCard), findsNWidgets(3));
    expect(tester.widget<AuthImage>(find.byType(AuthImage)).url,
        '/api/v1/boards/free/2/files/5/image?size=small',
        reason: '목록에서는 작은 사진을 받음');
    // 두 칸이라 셋째 글은 다음 줄.
    expect(tester.getTopLeft(find.text('사진 있는 글')).dy,
        tester.getTopLeft(find.text('사진 없는 글')).dy);
    expect(tester.getTopLeft(find.text('셋째 글')).dy,
        greaterThan(tester.getTopLeft(find.text('사진 있는 글')).dy));

    await tester.tap(find.text('셋째 글'));
    await tester.pumpAndSettle();
    expect(find.byType(ArticleScreen), findsOneWidget);
  });

  testWidgets('게시판 안내문은 정한 자리(본문 위나 아래)에 보인다', (tester) async {
    phone(tester);
    Future<void> open(bool top) async => show(
        tester,
        ArticleScreen(
            key: UniqueKey(),
            boardCode: 'free',
            articleId: 7,
            session: await session({
              'GET /api/v1/boards/free/articles/7': {
                'article': {'id': 7, 'title': '제목', 'content': '본문 글'},
                'postNotice': {
                  'top': top,
                  'bottom': !top,
                  'parts': [
                    {'text': '거래 전에 꼭 읽어 주세요. '},
                    {'text': 'https://a.kr', 'href': 'https://a.kr'}
                  ],
                },
              }
            })));

    final notice = find.textContaining('거래 전에', findRichText: true);
    double y(Finder finder) => tester.getTopLeft(finder.first).dy;
    await open(true);
    expect(y(notice), lessThan(y(find.text('본문 글'))));
    await open(false);
    expect(y(notice), greaterThan(y(find.text('본문 글'))));
  });

  testWidgets('글쓰기 양식은 새 글에만 채우고, 그대로 나가면 묻지 않는다', (tester) async {
    const board = BoardInfo(canWrite: true, writeTemplate: '제조사:\n모델명:');
    final me = await session({});
    Future<String> content(int? replyTo) async {
      await show(
          tester,
          ArticleWriteScreen(
              key: UniqueKey(),
              session: me,
              boardCode: 'free',
              board: board,
              replyTo: replyTo));
      return tester
          .widget<TextField>(find.byType(TextField).at(1))
          .controller!
          .text;
    }

    expect(await content(null), '제조사:\n모델명:');
    expect(
        tester
            .widget<PopScope>(find.byWidgetPredicate((w) => w is PopScope))
            .canPop,
        isTrue);
    expect(await content(3), isEmpty);
  });

  testWidgets('받은 쪽지를 신고한다. 신고할 수 없는 쪽지에는 메뉴가 없다', (tester) async {
    phone(tester);
    final sent = <String>[];
    Future<void> open(bool reportable) async => show(
        tester,
        MessageScreen(
            key: UniqueKey(),
            id: 5,
            session: await session({
              'GET /api/v1/messages/5': {
                'box': 'inbox',
                'title': '광고입니다',
                'content': '사세요',
                'counterpart': '장사꾼',
                'reportable': reportable,
              },
              'GET /api/v1/messages/5/report': {
                'summary': '광고입니다',
                'reasons': ['광고', '욕설'],
              },
              'POST /api/v1/messages/5/report': null,
            }, sent: sent)));

    await open(false);
    await tester.tap(find.byTooltip('쪽지 메뉴'));
    await tester.pumpAndSettle();
    expect(find.text('신고'), findsNothing);
    await tester.tapAt(const Offset(20, 700));
    await tester.pumpAndSettle();

    await open(true);
    await tester.tap(find.byTooltip('쪽지 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('신고'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('광고'));
    await tester.tap(find.text('신고하기'));
    await tester.pumpAndSettle();
    expect(sent, ['POST /api/v1/messages/5/report {"reason":"광고"}']);
    expect(find.text('신고했습니다.'), findsOneWidget);
  });
}
