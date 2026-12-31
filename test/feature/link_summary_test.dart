import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/article_screen.dart';
import 'package:javaboard_app/board/link_summary.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';

/// 글 속 링크의 AI 요약: 주소 아래에 출처와 제목만 보이고, 요약은 눌러 펴고, 내 글이면 지웁니다.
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

  Finder button() => find.bySemanticsLabel('AI 요약: 메모리 값 올라');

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
    testWidgets('$name: 홀로 있는 주소 아래에만 출처와 제목이 있고 요약은 눌러 편다', (tester) async {
      final opened = openedLinks(tester);
      await open(tester, body);
      expect(find.text('메모리 값 올라'), findsOneWidget);
      expect(find.text('가나경제'), findsOneWidget);
      expect(find.text('AI 요약'), findsOneWidget);
      expect(find.text('다른 글'), findsNothing);
      expect(find.byIcon(Icons.close), findsNothing);
      final summary = find.text('4분기 15% 상승');
      expect(summary, findsNothing, reason: '펴야 보인다');
      await tester.tap(button());
      await tester.pumpAndSettle();
      await tester.tap(summary);
      await tester.pumpAndSettle();
      expect(opened, isEmpty);
      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(summary, findsNothing);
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

  testWidgets('해외 링크는 펴면 요약 아래에 한국어로 이어지고, 받은 것은 다시 묻지 않는다', (tester) async {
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
    const waiting = '원문을 읽고 정리하는 중...';

    await tester.tap(find.bySemanticsLabel('AI 요약: 다른 글'));
    await tester.pumpAndSettle();
    expect(find.text('짧은 요약'), findsOneWidget);
    expect(asked.where((path) => path.contains('link-detail')), isEmpty,
        reason: '해외 링크만 묻는다');

    await tester.tap(button());
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('4분기 15% 상승'), findsOneWidget, reason: '기다리지 않고 바로');
    expect(find.text(waiting), findsOneWidget);
    answer.complete({'lines': [], 'problem': '원문을 읽지 못했습니다.'});
    await tester.pumpAndSettle();
    expect(find.text(waiting), findsNothing);
    expect(find.text('원문을 읽지 못했습니다.'), findsNothing);

    answer = Completer()
      ..complete({
        'lines': ['첫 줄이다.', '둘째 줄이다. ' * 8]
      });
    for (final shown in [findsNothing, findsOneWidget]) {
      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(find.text('첫 줄이다.'), shown);
    }
    for (final shown in [findsNothing, findsOneWidget]) {
      await tester.tap(button());
      await tester.pumpAndSettle();
      expect(find.text('첫 줄이다.'), shown);
    }
    expect(asked.where((path) => path.contains('link-detail')), [
      for (var i = 0; i < 2; i++)
        '/api/v1/boards/free/articles/7/link-detail?address=${Uri.encodeQueryComponent(news)}'
    ]);
  });

  testWidgets('펴는 단추와 ×는 겹치지 않고 손가락만큼 넓다', (tester) async {
    await open(tester, {'content': news}, mine: true);
    final press = tester.getRect(button());
    final remove = tester.getRect(find.bySemanticsLabel('요약 지우기: 메모리 값 올라'));
    for (final area in [press, remove]) {
      expect(area.width, greaterThanOrEqualTo(48));
      expect(area.height, greaterThanOrEqualTo(48));
    }
    expect(press.overlaps(remove), isFalse);
    expect(press.contains(tester.getCenter(find.text('AI 요약'))), isTrue);
    // 누르는 곳은 보이는 글자와 ×를 그대로 덮고, 모두 출처 바로 옆에 모여 있습니다.
    expect(remove.contains(tester.getCenter(find.byIcon(Icons.close))), isTrue);
    final source = tester.getRect(find.text('가나경제'));
    expect(press.left - source.right, inInclusiveRange(-1, 1));
  });

  testWidgets('X와 스레드의 글은 누구 글인지만 보이고, 내 글이면 지울 수 있다', (tester) async {
    const post = 'https://x.com/hong/status/20';
    await open(
        tester,
        {
          'content': post,
          'links': [
            {'address': post, 'source': 'X, 홍길동', 'more': false}
          ]
        },
        mine: true);
    expect(find.text('X, 홍길동'), findsOneWidget);
    expect(find.text('AI 요약'), findsNothing);
    final remove = find.bySemanticsLabel('요약 지우기: X, 홍길동');
    expect(tester.getSize(remove), const Size(48, 48));
    await tester.tapAt(tester.getRect(remove).bottomRight - const Offset(4, 4));
    await tester.pumpAndSettle();
    expect(find.text('지우기'), findsOneWidget);
  });

  testWidgets('사이트가 요약하지 않기로 한 글은 출처와 제목만 보이고 펼 것이 없다', (tester) async {
    await open(
        tester,
        {
          'content': news,
          'links': [
            {
              'address': news,
              'source': '가나신문',
              'title': '국회 본회의 열림',
              'summary': null,
              'more': false
            }
          ]
        },
        mine: true);
    expect(find.text('가나신문'), findsOneWidget);
    expect(find.text('국회 본회의 열림'), findsOneWidget);
    expect(find.text('AI 요약'), findsNothing);
    expect(find.bySemanticsLabel('요약 지우기: 국회 본회의 열림'), findsOneWidget);
  });

  test('요약이 없는 서버의 글도 그대로 읽는다', () {
    expect(LinkSummary.listFrom(null), isEmpty);
    expect(LinkSummary.listFrom([<String, dynamic>{}]).single.source, isNull);
  });
}
