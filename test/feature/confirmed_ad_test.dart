import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/feed_row.dart';
import 'package:javaboard_app/widgets/faint_color.dart';

import '../support/fake_server.dart';
import '../support/word_box.dart';

/// 관리자가 광고로 확인한 글의 "광고" 표시와 취소선, AI가 신고한 내 글과 댓글의 수정 막기.
void main() {
  setUpAll(loadPhoneFont);

  bool struck(WidgetTester tester, String title) {
    final text = tester
        .widget<RichText>(find.textContaining(title, findRichText: true).first);
    var found = false;
    text.text.visitChildren((span) {
      if (span is TextSpan && (span.text ?? '').contains(title)) {
        found = span.style?.decoration == TextDecoration.lineThrough;
        if (found) expect(span.style?.decorationThickness, lessThan(1));
      }
      return true;
    });
    return found;
  }

  testWidgets('목록: 광고로 확인된 글만 자물쇠 대신 "광고"와 취소선', (tester) async {
    phone(tester, size: const Size(360, 640));
    await show(
        tester,
        const Material(
          child: Column(children: [
            ArticleTile(
                title: '재택 부업',
                meta: Text('글쓴이'),
                comments: 3,
                secret: true,
                confirmedAd: true),
            ArticleTile(title: '견적 문의', meta: Text('글쓴이'), secret: true),
          ]),
        ));
    await tester.pumpAndSettle();
    expect(find.text('광고'), findsOneWidget);
    expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    expect(struck(tester, '재택 부업'), isTrue);
    final mark = find.text('광고');
    expect(tester.widget<Text>(mark).style?.color,
        faintColor(tester.element(mark)));
    expect(struck(tester, '견적 문의'), isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('AI가 신고한 내 글과 댓글: 수정을 누르면 까닭을 알린다', (tester) async {
    phone(tester, size: const Size(360, 1600));
    final sent = <String>[];
    final session = await sessionWith({
      'GET /api/v1/boards/free': {
        'board': {'secretMode': 'OPTIONAL', 'listScope': 'ALL'},
        'permissions': {'write': true, 'comment': true},
        'postForm': true,
      },
      'GET /api/v1/boards/free/articles/7': {
        'article': {
          'id': 7,
          'title': '재택 부업',
          'content': '본문',
          'mine': true,
          'secret': true,
          'confirmedAd': true,
        },
        'permissions': {'comment': true},
        'own': {'editRefusal': '광고로 신고된 글은 수정할 수 없습니다.'},
        'comments': {
          'count': 1,
          'items': [
            {
              'id': 34,
              'author': '나',
              'content': '싸게 팝니다',
              'mine': true,
              'reportedAd': true,
            }
          ],
          'pages': {'current': 1, 'total': 1},
        },
      },
    }, sent: sent);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.pumpAndSettle();
    expect(find.byType(AdMark), findsOneWidget);
    await tester.tap(wordBox('수정').first);
    await tester.pumpAndSettle();
    expect(find.text('광고로 신고된 글은 수정할 수 없습니다.'), findsOneWidget);
    await tester.pumpAndSettle(const Duration(seconds: 10));

    await tester.tap(find.byTooltip('댓글 메뉴'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정').last);
    await tester.pumpAndSettle();
    expect(find.text('광고로 신고된 댓글은 수정할 수 없습니다.'), findsOneWidget);
    expect(sent.where((s) => s.startsWith('PUT')), isEmpty);
  });
}
