import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_widget_from_html_core/flutter_widget_from_html_core.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/widgets/auth_image.dart';
import 'package:javaboard_app/widgets/comment_media.dart';
import 'package:javaboard_app/widgets/rich_body.dart';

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
}
