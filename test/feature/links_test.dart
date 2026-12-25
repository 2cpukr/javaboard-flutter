import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/models.dart';
import 'package:javaboard_app/screens/article_screen.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

import '../support/fake_server.dart';

/// 글자만 있는 글("간단히"로 쓴 글, 댓글)의 주소와 복사.
void main() {
  List<String?> links(String text) =>
      linkParts(text).map((part) => part.href).nonNulls.toList();

  List<(String, bool)> cut(String text) => [
        for (final TextPart(:text, :href) in linkParts(text))
          (text, href != null)
      ];

  // 서버의 LinkedTextTest와 같은 글들: 웹과 앱이 같은 자리에서 자르는지 봅니다.
  test('주소 뒤의 문장 부호는 주소가 아니다', () {
    expect(cut('블로그(https://example.com/a?b=1), 깃허브 http://git.example.org.'), [
      ('블로그(', false),
      ('https://example.com/a?b=1', true),
      ('), 깃허브 ', false),
      ('http://git.example.org', true),
      ('.', false),
    ]);
  });

  test('주소 안에서 연 괄호는 주소에 남는다', () {
    const wiki = 'https://en.wikipedia.org/wiki/Xeon_(brand)';
    expect(links(wiki), [wiki]);
    expect(links('($wiki).'), [wiki]);
    expect(links('자료(https://example.com/a), 옛 글 (https://example.com/b)'),
        ['https://example.com/a', 'https://example.com/b']);
  });

  test('주소에 붙여 쓴 한글은 이어지는 문장, 주소 안의 한글은 주소다', () {
    expect(cut('https://example.com/a.html을 보세요'),
        [('https://example.com/a.html', true), ('을 보세요', false)]);
    expect(links('https://example.com(제조사)과 https://example.org/a?b=1에서'),
        ['https://example.com', 'https://example.org/a?b=1']);
    expect(links('https://namu.wiki/w/제온 https://example.com/찾기?q=서버+메모리'),
        ['https://namu.wiki/w/제온', 'https://example.com/찾기?q=서버+메모리']);
  });

  test('http(s)가 아니거나 앞부분뿐인 것은 글자로 둔다', () {
    const text = 'javascript:alert(1) https:// ftp://x';
    expect(cut(text), [(text, false)]);
    expect(linkParts(''), isEmpty);
  });

  testWidgets('"간단히"로 쓴 글과 댓글의 주소를 누르면 브라우저로 열린다', (tester) async {
    phone(tester, size: const Size(390, 1600));
    final opened = openedLinks(tester);
    final session = await sessionWith({
      'GET /api/v1/boards/free/articles/7': {
        'article': {'id': 7, 'title': '글', 'content': 'https://a.kr/본문'},
        'comments': {
          'items': [
            {'id': 1, 'author': '회원', 'content': 'https://example.com/a'}
          ],
          'count': 1,
        },
      },
    });
    await show(tester,
        ArticleScreen(session: session, boardCode: 'free', articleId: 7));
    await tester.tap(find.text('https://a.kr/본문'));
    await tester.tap(find.text('https://example.com/a'));
    await tester.pumpAndSettle();
    expect(opened,
        ['https://a.kr/${Uri.encodeComponent('본문')}', 'https://example.com/a']);
  });

  testWidgets('본문과 댓글은 길게 눌러 글자를 복사한다', (tester) async {
    phone(tester, size: const Size(390, 1600));
    final copied = <String>[];
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied.add('${(call.arguments as Map)['text']}');
      }
      return null;
    });
    addTearDown(() => tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null));
    for (final content in [
      {'content': '본문글자'},
      {'contentHtml': '<p>본문글자</p>'},
    ]) {
      copied.clear();
      final session = await sessionWith({
        'GET /api/v1/boards/free/articles/7': {
          'article': {'id': 7, 'title': '글', ...content},
          'comments': {
            'items': [
              {'id': 1, 'author': '회원', 'content': '댓글글자'}
            ],
            'count': 1,
          },
        },
      });
      await show(
          tester,
          ArticleScreen(
              key: UniqueKey(),
              session: session,
              boardCode: 'free',
              articleId: 7));
      for (final text in ['본문글자', '댓글글자']) {
        await tester.longPress(find.text(text, findRichText: true).last);
        await tester.pumpAndSettle();
        await tester.tap(find.text('Copy'));
        await tester.pumpAndSettle();
      }
      expect(copied, ['본문글자', '댓글글자']);
    }
  });
}
