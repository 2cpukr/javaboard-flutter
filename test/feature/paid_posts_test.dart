import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_list_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/javaboard_app.dart';

import '../support/fake_server.dart';

/// 글쓴이가 값을 내고 맨 위에 보이는 글: 공지 아래에 "광고" 상자를 붙이고, 제자리의 같은 글에는 붙이지 않습니다.
void main() {
  setUpAll(loadPhoneFont);

  Map<String, Object?> row(int id, String title) =>
      {'id': id, 'title': title, 'author': '글쓴이', 'date': '01-01'};

  testWidgets('공지, 광고, 보통 글의 순서로 보이고 줄 높이는 같다', (tester) async {
    phone(tester, size: const Size(360, 1200));
    final session = await sessionWith({
      'GET /api/v1/boards/market/articles': {
        'notices': [row(1, '장터 공지')],
        'top': [row(2, '서버 팝니다')],
        'rows': [row(3, '램 팝니다'), row(2, '서버 팝니다')],
        'page': 1,
        'totalPages': 1,
      },
    });
    await show(
        tester,
        ArticleListScreen(
            session: session, board: const BoardItem('market', '중고장터')));
    expect(findTitle('서버 팝니다'), findsNWidgets(2));
    expect(find.byType(PaidMark), findsOneWidget);
    expect(find.byType(NoticeMark), findsOneWidget);
    expect(find.byType(AdMark), findsNothing);
    double at(Finder finder) => tester.getTopLeft(finder).dy;
    expect(at(find.byType(NoticeMark)), lessThan(at(find.byType(PaidMark))));
    expect(at(find.byType(PaidMark)), lessThan(at(findTitle('램 팝니다'))));
    expect(tester.getSize(find.byType(PaidMark)).height, 20);
    final tiles = find.byType(ArticleTile);
    expect(tester.getSize(tiles.at(1)), tester.getSize(tiles.at(2)));
    expect(find.bySemanticsLabel(RegExp('^광고\n서버 팝니다')), findsOneWidget);
  });
}
