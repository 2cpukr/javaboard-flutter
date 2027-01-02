import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/board/gallery_card.dart';
import 'package:javaboard_app/board/post_notice.dart';
import 'package:javaboard_app/board/rich_body.dart';
import 'package:javaboard_app/editor/article_write_screen.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/message/message_screen.dart';
import 'package:javaboard_app/photo/auth_image.dart';

import '../support/fake_server.dart';

/// 갤러리 목록, 게시판 안내문, 글쓰기 양식, 쪽지 신고.
void main() {
  const free = BoardItem('free', '자유게시판');

  testWidgets('갤러리 게시판은 공지만 줄로, 글은 사진 카드로 보인다', (tester) async {
    phone(tester);
    Map<String, dynamic> row(int id, String title) =>
        {'id': id, 'title': title, 'author': '글쓴이', 'date': '12-21'};
    await show(
        tester,
        ArticleListScreen(
            board: free,
            session: await sessionWith({
              'GET /api/v1/boards/free': {'board': {}, 'skin': 'gallery'},
              'GET /api/v1/boards/free/articles': {
                'notices': [row(1, '공지글')],
                'rows': [row(2, '사진 있는 글'), row(3, '사진 없는 글'), row(4, '셋째 글')],
                'pictures': {'2': '/api/v1/boards/free/2/files/5/image'},
                'page': 1,
                'totalPages': 1,
              },
            })));
    expect(find.byType(NoticeMark), findsOneWidget);
    expect(find.byType(GalleryCard), findsNWidgets(3));
    expect(tester.widget<AuthImage>(find.byType(AuthImage)).url,
        '/api/v1/boards/free/2/files/5/image?size=small',
        reason: '목록에서는 작은 사진을 받음');
    // 두 칸이라 셋째 글은 다음 줄.
    expect(tester.getTopLeft(findTitle('사진 있는 글')).dy,
        tester.getTopLeft(findTitle('사진 없는 글')).dy);
    expect(tester.getTopLeft(findTitle('셋째 글')).dy,
        greaterThan(tester.getTopLeft(findTitle('사진 있는 글')).dy));

    await tester.tap(findTitle('셋째 글'));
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
            session: await sessionWith({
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

  testWidgets('게시판 안내문은 글쓰기·답글·수정 화면의 맨 위에도 보인다', (tester) async {
    phone(tester);
    final me = await sessionWith({});
    Future<void> open(Object? notice, [int? replyTo, ArticleDetail? editing]) =>
        show(
            tester,
            ArticleWriteScreen(
                key: UniqueKey(),
                session: me,
                boardCode: 'free',
                board: BoardInfo.from({'postNotice': notice}),
                replyTo: replyTo,
                editing: editing));

    final band = find.byType(PostNoticeBand);
    final mine = ArticleDetail.from({
      'article': {'id': 7, 'title': '제목', 'content': '본문', 'mine': true}
    });
    for (final (replyTo, editing) in [(null, null), (3, null), (null, mine)]) {
      await open({
        'top': false,
        'bottom': true,
        'parts': [
          {'text': '거래 전에 꼭 읽어 주세요. '},
          {'text': 'https://a.kr', 'href': 'https://a.kr'}
        ],
      }, replyTo, editing);
      expect(
          find.descendant(
              of: band,
              matching: find.textContaining('거래 전에', findRichText: true)),
          findsOneWidget);
      expect(
          tester.getTopLeft(band), tester.getBottomLeft(find.byType(AppBar)));
      expect(tester.getSize(band).width, 390);
    }
    await open(null);
    expect(band, findsNothing);
  });

  testWidgets('웹편집기로 쓴 안내문은 글과 쓰는 화면에 꾸민 모양으로 보인다', (tester) async {
    final me = await sessionWith({});
    await show(
        tester,
        ArticleWriteScreen(
            session: me,
            boardCode: 'free',
            board: BoardInfo.from({
              'postNotice': {
                'top': true,
                'parts': [
                  {'text': '꼭 읽기'}
                ],
                'html': '<ul><li><p><strong>꼭</strong> 읽기</p></li></ul>'
              }
            })));
    final shown = find.descendant(
        of: find.byType(PostNoticeBand), matching: find.byType(RichBody));
    expect(tester.widget<RichBody>(shown).html, contains('<strong>꼭</strong>'));
    expect(find.textContaining('읽기', findRichText: true), findsOneWidget,
        reason: '글자로 한 번 더 보이지 않음');
  });

  testWidgets('긴 안내문은 여섯 줄 높이까지만 차지하고 그 안에서 내려 본다', (tester) async {
    final me = await sessionWith({});
    for (final scale in [1.0, 2.0]) {
      phone(tester, size: const Size(360, 640), textScale: scale);
      await show(
          tester,
          ArticleWriteScreen(
              key: UniqueKey(),
              session: me,
              boardCode: 'free',
              board: BoardInfo(
                  notice: PostNotice([
                for (var i = 1; i <= 40; i++) TextPart('$i번째 줄\n', null)
              ]))));
      final band = find.byType(PostNoticeBand);
      final text = find.descendant(of: band, matching: find.byType(RichText));
      final place = tester.getRect(band);
      expect(place.height, 6 * 21 + 20 + 1);
      final before = tester.getTopLeft(text).dy;
      await tester.drag(band, const Offset(0, -120));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(text).dy, lessThan(before));
      expect(tester.getRect(band), place, reason: '제목과 본문 칸은 그 자리에');
    }
  });

  testWidgets('글쓰기 양식은 새 글에만 채우고, 그대로 나가면 묻지 않는다', (tester) async {
    const board = BoardInfo(canWrite: true, writeTemplate: '제조사:\n모델명:');
    final me = await sessionWith({});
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
            session: await sessionWith({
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
    expect(find.byTooltip('쪽지 메뉴'), findsNothing);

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
