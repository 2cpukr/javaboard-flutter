import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/link_summary.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';

/// 글 속 링크의 AI 요약: 주소 아래에 보이고, 주소만 눌리고, 내 글이면 지웁니다.
void main() {
  const news = 'https://news.example.com/economy/202612/server-memory-price';
  const other = 'https://example.com/a';
  const links = [
    {
      'address': news,
      'source': '가나경제',
      'title': '메모리 값 올라',
      'summary': '4분기 15% 상승'
    },
    {'address': other, 'title': '다른 글', 'summary': '짧은 요약'},
  ];

  Future<List<String>> open(WidgetTester tester, Map<String, Object?> body,
      {bool mine = false}) async {
    phone(tester, size: const Size(390, 1600));
    final sent = <String>[];
    var removed = false;
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': (_) => {
            'article': {
              'id': 7,
              'title': '글',
              'mine': mine,
              'links': removed ? const [] : links,
              ...body,
            },
          },
      'DELETE /api/v1/boards/free/articles/7/link-summary': (_) {
        removed = true;
        return null;
      },
    }, sent: sent);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.pumpAndSettle();
    return sent;
  }

  for (final (name, body) in [
    ('글자만 쓴 글', {'content': '보세요\n$news\n문장 속 $other 링크'}),
    (
      '편집기로 쓴 글',
      {
        'contentHtml': '<p>보세요<br><a href="$news">$news</a></p>'
            '<p>문장 속 <a href="$other">$other</a> 링크</p>'
      }
    ),
  ]) {
    testWidgets('$name: 홀로 있는 주소 아래에만 요약이 있고 주소만 눌린다', (tester) async {
      final opened = openedLinks(tester);
      await open(tester, body);
      expect(find.text('메모리 값 올라'), findsOneWidget);
      expect(find.text('가나경제'), findsOneWidget);
      expect(find.text('AI 요약'), findsOneWidget);
      expect(find.text('다른 글'), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      await tester.tap(find.text('4분기 15% 상승'));
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      final address = find.byType(LongAddress);
      expect(tester.getSize(address).height, lessThan(40), reason: '한 줄');
      await tester.tap(address);
      await tester.pumpAndSettle();
      expect(opened, [news]);
    });
  }

  testWidgets('내 글이면 ×로 지우고 주소는 남는다', (tester) async {
    final sent = await open(tester, {'content': news}, mine: true);
    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    await tester.tap(find.text('지우기'));
    await tester.pumpAndSettle();
    expect(sent.where((call) => call.startsWith('DELETE')), hasLength(1));
    expect(find.byType(LinkWithSummary), findsNothing);
    expect(find.text(news), findsOneWidget);
  });

  testWidgets('해외 링크는 펴면 한국어로 자세히 보이고, 한 번만 묻는다', (tester) async {
    phone(tester, size: const Size(390, 1600));
    final asked = <String>[];
    var answer = Completer<Object?>();
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': (_) => {
            'article': {
              'id': 7,
              'title': '글',
              'content': '$news\n$other',
              'links': [
                {...links.first, 'more': true},
                links.last
              ],
            },
          },
      'GET /api/v1/boards/free/articles/7/link-detail': (_) => answer.future,
    }, asked: asked);
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.pumpAndSettle();
    final more = find.text('한국어로 자세히 보기');
    expect(more, findsOneWidget, reason: '해외 링크에만');
    await tester.tap(more);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('원문을 읽고 정리하는 중...'), findsOneWidget);
    await tester.tap(more);
    answer.complete({'lines': [], 'problem': '원문을 읽지 못했습니다.'});
    await tester.pumpAndSettle();
    expect(find.text('원문을 읽지 못했습니다.'), findsOneWidget);

    answer = Completer()
      ..complete({
        'lines': ['첫 줄이다.', '둘째 줄이다. ' * 8]
      });
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('첫 줄이다.'), findsOneWidget);
    expect(find.text('원문을 읽지 못했습니다.'), findsNothing);
    await tester.tap(find.text('접기'));
    await tester.pumpAndSettle();
    expect(find.text('첫 줄이다.'), findsNothing);
    await tester.tap(more);
    await tester.pumpAndSettle();
    expect(find.text('첫 줄이다.'), findsOneWidget);
    expect(asked.where((path) => path.contains('link-detail')), [
      for (var i = 0; i < 2; i++)
        '/api/v1/boards/free/articles/7/link-detail?address=${Uri.encodeQueryComponent(news)}'
    ]);
  });

  test('요약이 없는 서버의 글도 그대로 읽는다', () {
    expect(LinkSummary.listFrom(null), isEmpty);
    expect(LinkSummary.listFrom([<String, dynamic>{}]).single.source, isNull);
  });
}
