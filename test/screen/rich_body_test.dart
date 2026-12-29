import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:javaboard_app/board/code_block.dart';
import 'package:javaboard_app/board/comment_media.dart';
import 'package:javaboard_app/board/rich_body.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/auth_image.dart';

/// 웹 편집기로 쓴 글이 웹과 같은 모양으로 보이는지.
void main() {
  Future<void> show(WidgetTester tester, String html) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: SingleChildScrollView(
                child: RichBody(html,
                    api: ApiClient(baseUrl: 'http://server'),
                    style: const TextStyle(color: Colors.black))))));
    await tester.pumpAndSettle();
  }

  /// [text]가 든 글자 조각의 모양.
  TextStyle? styleOf(WidgetTester tester, String text) {
    TextStyle? found;
    for (final rich in tester.widgetList<RichText>(find.byType(RichText))) {
      void visit(InlineSpan span, TextStyle? parent) {
        if (span is! TextSpan) return;
        final style = parent?.merge(span.style) ?? span.style;
        if (span.text?.contains(text) ?? false) found = style;
        span.children?.forEach((child) => visit(child, style));
      }

      visit(rich.text, null);
    }
    return found;
  }

  testWidgets('글자색과 정렬이 웹과 같다', (tester) async {
    await show(
        tester,
        '<p class="text-align-center">가운데 <span class="text-color-red">빨강</span></p>'
        '<p>보통 <span class="text-color-none">모르는 색</span></p>');
    expect(styleOf(tester, '빨강')?.color, const Color(0xffdc2626));
    expect(styleOf(tester, '모르는 색')?.color, Colors.black);
    final centered = tester
        .widgetList<RichText>(find.byType(RichText))
        .firstWhere((rich) => rich.text.toPlainText().contains('가운데'));
    expect(centered.textAlign, TextAlign.center);
  });

  /// [text]만 든 줄이 놓인 자리.
  Rect lineOf(WidgetTester tester, String text) =>
      tester.getRect(find.text(text, findRichText: true));

  testWidgets('엔터를 친 다음 줄은 바로 아래에 붙고 빈 줄이 문단을 나눈다', (tester) async {
    await show(
        tester,
        '<p>CPU 7302P</p><p>메모리 64GB * 8장</p><p><br></p><p>아래 문단</p>'
        '<pre><code>lspci</code></pre><p>코드 뒤</p>'
        '<ul><li><p>팬</p><p>세 개</p></li></ul>');
    final first = lineOf(tester, 'CPU 7302P');
    final second = lineOf(tester, '메모리 64GB * 8장');
    final next = lineOf(tester, '아래 문단');
    expect(second.top, moreOrLessEquals(first.bottom, epsilon: 0.5));
    expect(
        next.top - second.bottom, moreOrLessEquals(first.height, epsilon: 0.5));
    expect(lineOf(tester, '세 개').top,
        moreOrLessEquals(lineOf(tester, '팬').bottom, epsilon: 0.5));
    // 글과 코드 상자 사이는 띄웁니다.
    final code = tester.getRect(find.byType(CodeBlock));
    expect(code.top - next.bottom, greaterThan(8));
    expect(lineOf(tester, '코드 뒤').top - code.bottom, greaterThan(8));
  });

  testWidgets('막 쓴 글의 미리보기에도 빈 줄이 보인다', (tester) async {
    await show(
        tester,
        '<p>위</p><p></p><p>아래</p>'
        '<p class="text-align-center"></p><p>더 아래</p>');
    final line = lineOf(tester, '위').height;
    expect(lineOf(tester, '아래').top - lineOf(tester, '위').bottom,
        moreOrLessEquals(line, epsilon: 0.5));
    expect(lineOf(tester, '더 아래').top - lineOf(tester, '아래').bottom,
        moreOrLessEquals(line, epsilon: 0.5));
  });

  testWidgets('띄어 쓴 칸은 그대로 보이고 긴 줄은 꺾인다', (tester) async {
    const columns = '3.3V    |  3.31   |  정상';
    final long = 'nvme0n1   ${'Samsung  PM9A3  ' * 20}끝';
    await show(
        tester,
        '<p>$columns</p><p>$long</p><p><br></p>'
        '<ul><li><p>12V   11.98</p></li></ul><h2>측정  결과</h2>');
    final one = lineOf(tester, columns).height;
    expect(lineOf(tester, long).height, greaterThan(one * 2));
    expect(lineOf(tester, long).right,
        lessThanOrEqualTo(tester.getRect(find.byType(RichBody)).right));
    expect(find.text('12V   11.98', findRichText: true), findsOneWidget);
    expect(find.text('측정  결과', findRichText: true), findsOneWidget);
  });

  testWidgets('할 일 목록은 네모 칸으로, 한 일은 줄을 긋는다', (tester) async {
    await show(
        tester,
        '<ul class="rich-tasks">'
        '<li class="rich-task done"><span class="rich-check" aria-hidden="true"></span>'
        '<span class="sr-only">완료: </span><div><p>한 일</p></div></li>'
        '<li class="rich-task"><span class="rich-check" aria-hidden="true"></span>'
        '<span class="sr-only">할 일: </span><div><p>남은 일</p></div></li></ul>');
    expect(find.byIcon(Icons.check_box), findsOneWidget);
    expect(find.byIcon(Icons.check_box_outline_blank), findsOneWidget);
    expect(styleOf(tester, '한 일')?.decoration, TextDecoration.lineThrough);
    expect(
        styleOf(tester, '남은 일')?.decoration, isNot(TextDecoration.lineThrough));
    expect(find.textContaining('완료: ', findRichText: true), findsNothing);
  });

  testWidgets('유튜브는 누르면 재생하는 자리로, 다른 iframe은 보이지 않는다', (tester) async {
    await show(
        tester,
        '<p>앞</p><div class="editor-youtube">'
        '<iframe src="https://www.youtube-nocookie.com/embed/abc_123-x"></iframe></div>'
        '<iframe src="https://evil.example/embed/abc"></iframe><p>뒤</p>');
    final video =
        tester.widget<CommentVideoView>(find.byType(CommentVideoView)).video;
    expect(video.url, 'https://www.youtube.com/watch?v=abc_123-x');
    expect(video.embedUrl, 'https://www.youtube-nocookie.com/embed/abc_123-x');
    expect(find.text('유튜브에서 보기'), findsOneWidget);
  });

  for (final end in ['', '?loop=1']) {
    testWidgets('틱톡은 세로 영상 자리로 보인다 "$end"', (tester) async {
      final player = 'https://www.tiktok.com/player/v1/7234567890123456789$end';
      await show(
          tester,
          '<div class="editor-tiktok"><iframe src="$player"></iframe></div>'
          '<iframe src="https://www.tiktok.com/player/v1/7/../../evil"></iframe>');
      final video =
          tester.widget<CommentVideoView>(find.byType(CommentVideoView)).video;
      expect(video.url, 'https://www.tiktok.com/@/video/7234567890123456789');
      expect(video.embedUrl, player);
      expect(video.vertical, isTrue);
      expect(find.text('틱톡에서 보기'), findsOneWidget);
    });
  }

  testWidgets('글쓴이가 정한 크기의 사진은 글 폭의 그만큼으로 보인다', (tester) async {
    await show(
        tester,
        '<img src="/a.png" class="rich-size-40"><img src="/b.png">'
        '<img src="/c.png" class="rich-image rich-size-95">'
        '<img src="/d.png" class="rich-size-400">');
    final whole = tester.getSize(find.byType(RichBody)).width;
    final photos = find.byType(AuthImage).evaluate().map((e) => e.size!.width);
    expect(photos, [
      moreOrLessEquals(whole * 0.4),
      moreOrLessEquals(whole),
      moreOrLessEquals(whole * 0.95),
      moreOrLessEquals(whole),
    ]);
    expect(tester.getTopLeft(find.byType(AuthImage).first).dx,
        tester.getTopLeft(find.byType(RichBody)).dx);
  });

  testWidgets('사진은 글쓴이가 정렬한 자리에 보인다', (tester) async {
    await show(
        tester,
        '<img src="/a.png" class="rich-size-40 text-align-center">'
        '<img src="/b.png" class="rich-size-40 text-align-right">'
        '<img src="/c.png" class="rich-size-40">');
    final body = tester.getRect(find.byType(RichBody));
    final photos = find.byType(AuthImage);
    expect(tester.getRect(photos.at(0)).center.dx,
        moreOrLessEquals(body.center.dx));
    expect(tester.getRect(photos.at(1)).right, moreOrLessEquals(body.right));
    expect(tester.getRect(photos.at(2)).left, moreOrLessEquals(body.left));
    expect(
        tester.getSize(photos.at(0)).width, moreOrLessEquals(body.width * 0.4));
  });

  testWidgets('크기를 정하지 않은 작은 사진도 정렬한 자리에 보인다', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: SingleChildScrollView(
            child: SizedPhoto(['text-align-center'],
                child:
                    SizedBox(width: 40, height: 20, child: Placeholder())))));
    final photo = tester.getRect(find.byType(Placeholder));
    expect(photo.size, const Size(40, 20));
    expect(photo.center.dx,
        moreOrLessEquals(tester.getCenter(find.byType(MaterialApp)).dx));
  });

  testWidgets('사진 설명은 사진 아래 가운데에 보인다', (tester) async {
    await show(
        tester,
        '<figure class="rich-figure rich-size-40"><img src="/a.png" alt="">'
        '<figcaption>상자 앞면</figcaption></figure>');
    final photo = tester.getRect(find.byType(AuthImage));
    final caption = tester.getRect(find.text('상자 앞면'));
    expect(photo.width,
        moreOrLessEquals(tester.getSize(find.byType(Scaffold)).width * 0.4));
    expect(caption.top, greaterThan(photo.bottom));
    expect(caption.center.dx, moreOrLessEquals(photo.center.dx, epsilon: 1));
  });

  testWidgets('나란히 놓은 사진은 한 줄에 같은 높이로 보인다', (tester) async {
    await show(
        tester,
        '<div class="rich-row">'
        '<figure class="rich-figure rich-shape-18"><img src="/a.png"><figcaption>앞</figcaption></figure>'
        '<figure class="rich-figure rich-shape-8"><img src="/b.png"></figure>'
        // 막 쓴 글의 미리보기: 모양 없이 사진만.
        '<img src="/c.png"></div>');
    final photos = [
      for (final photo in find.byType(TapPhoto).evaluate())
        tester.getRect(find.byWidget(photo.widget))
    ];
    expect(photos, hasLength(3));
    for (final photo in photos) {
      expect(photo.top, photos.first.top);
      expect(photo.height, moreOrLessEquals(photos.first.height, epsilon: 1));
    }
    expect(photos[0].width / photos[1].width,
        moreOrLessEquals(18 / 8, epsilon: 0.01));
    expect(photos.last.right,
        moreOrLessEquals(tester.getRect(find.byType(RichBody)).right));
  });

  testWidgets('코드는 색이 있고 단추로 복사한다', (tester) async {
    String? copied;
    tester.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'Clipboard.setData') {
        copied = (call.arguments as Map)['text'] as String;
      }
      return null;
    });
    // 색은 따로 도는 isolate가 찾아 와서, 진짜 시간으로 기다립니다.
    await tester.runAsync(() async {
      await show(
          tester,
          '<pre><code>server {\n    listen 80;\n    server_name a.com;\n}</code></pre>'
          '<pre><code>오늘은 그냥 글</code></pre>');
      while (styleOf(tester, '80')?.color == Colors.black) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
        await tester.pump();
      }
    });
    expect(styleOf(tester, '80')?.color, const Color(0xffc2410c));
    expect(styleOf(tester, '그냥')?.color, Colors.black);
    await tester.tap(find.byTooltip('코드 복사').first);
    await tester.pump();
    expect(copied, 'server {\n    listen 80;\n    server_name a.com;\n}');
    expect(find.text('복사했습니다.'), findsOneWidget);
  });

  testWidgets('작은 사진은 정한 크기까지 키우지 않는다', (tester) async {
    await tester.pumpWidget(const MaterialApp(
        home: SingleChildScrollView(
            child: SizedPhoto(['rich-size-50'],
                child:
                    SizedBox(width: 40, height: 20, child: Placeholder())))));
    expect(tester.getSize(find.byType(Placeholder)), const Size(40, 20));
  });

  testWidgets('표 안의 사진도 크기를 정할 수 있다', (tester) async {
    await show(
        tester,
        '<div class="rich-table"><table><tbody><tr>'
        '<td><img src="/a.png" class="rich-size-40"></td><td>값</td>'
        '</tr></tbody></table></div>');
    expect(tester.takeException(), isNull);
    expect(find.byType(AuthImage), findsOneWidget);
  });

  testWidgets('표의 칸에 테두리가 있다', (tester) async {
    await show(
        tester,
        '<div class="rich-table"><table><tbody><tr><th>이름</th><td>값</td></tr>'
        '</tbody></table></div>');
    final cells = tester.widgetList<HtmlTableCell>(find.byType(HtmlTableCell));
    expect(cells, hasLength(2));
    expect(cells.every((cell) => cell.border != null), isTrue);
  });

  testWidgets('합친 칸은 합친 만큼 자리를 차지한다', (tester) async {
    await show(
        tester,
        '<div class="rich-table"><table><tbody>'
        '<tr><td colspan="2"><p>제목</p></td></tr>'
        '<tr><td rowspan="2"><p>램</p></td>'
        '<td><p class="text-align-right">10</p></td></tr>'
        '<tr><td><p class="text-align-right">20</p></td></tr>'
        '</tbody></table></div>');
    expect(tester.takeException(), isNull);
    Rect cell(String words) => tester.getRect(find.ancestor(
        of: find.text(words, findRichText: true),
        matching: find.byType(HtmlTableCell)));
    expect(cell('제목').width, closeTo(cell('램').width + cell('10').width, 2));
    expect(cell('램').height, closeTo(cell('10').height + cell('20').height, 2));
    expect(cell('10').left, cell('20').left);
  });
}
