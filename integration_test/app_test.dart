import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:javaboard_app/board/word_box.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/main.dart' as app;

/// 가상 안드로이드 폰에서 진짜 javaboard 서버(tool/test_server.sh)에 붙어 주요 화면을 눌러 봅니다:
/// 가입 → 글쓰기 → 댓글 → 앱 다시 켜기(로그인 유지) → 로그아웃 → 로그인 → 글 수정·삭제 → 편집기 열기.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('가입하고 글과 댓글을 쓰고, 다시 로그인해 고치고 지운다', (tester) async {
    // 서버를 다시 켜지 않고 또 돌려도 되게 아이디를 매번 다르게.
    final id = DateTime.now().millisecondsSinceEpoch.toRadixString(36);
    final username = 'app$id';
    final password = 'App-$id-1234';
    final title = '가상 폰에서 쓴 글 $id';

    // 설치된 앱의 버전(pubspec.yaml)과 플랫폼을 서버에 알립니다.
    expect(await appVersionHeaders(), {
      'X-App-Version': matches(r'^\d+\.\d+\.\d+$'),
      'X-App-Platform': 'android',
    });

    await app.main();
    await tester.see(find.text('javaboard'));

    // 가입하면 바로 로그인됩니다.
    await tester.tapOn(find.byTooltip('마이페이지'));
    await tester.tapOn(find.widgetWithText(FilledButton, '로그인'));
    await tester.tapOn(find.text('회원가입'));
    // 틀리게 쓴 것은 보내기 전에 앱이 서버의 규칙으로 알립니다.
    await tester.type('비밀번호', 'app');
    await tester.type('아이디', username);
    await tester.see(find.textContaining('비밀번호에 더 필요한 것'));
    await tester.type('비밀번호', password);
    await tester.type('닉네임', '앱$id');
    await tester.type('이메일', '$username@example.com');
    await tester.tapOn(find.byType(CheckboxListTile), scroll: true);
    await tester.tapOn(find.text('가입하기'), scroll: true);
    await tester.see(find.text('로그아웃'), scroll: true);

    // 게시판을 열고 글과 댓글을 씁니다.
    const comment = '첫 댓글입니다.';
    const body = '본문입니다. 한글과 😀 그림 글자.';
    await tester.tapOn(find.byTooltip('게시판'));
    await tester.tapOn(find.text('앱 시험 게시판'));
    await tester.tapOn(find.byTooltip('글쓰기'));
    await tester.type('제목', title);
    await tester.type('내용', body);
    await tester.tapOn(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.see(find.text(body));
    // 너무 짧으면 서버의 이유가 보입니다.
    await tester.type('댓글을 입력하세요', '첫');
    await tester.tapOn(find.byTooltip('댓글'));
    await tester.see(find.textContaining('자 이상 입력하세요'));
    await tester.type('댓글을 입력하세요', comment);
    await tester.tapOn(find.byTooltip('댓글'));
    await tester.see(find.text('댓글 1'), scroll: true);
    await tester.see(find.text(comment), scroll: true);

    // 앱을 새로 켜도 로그인이 남아 있습니다(토큰은 폰의 안전한 저장소에).
    await tester.pumpWidget(const SizedBox());
    await app.main();
    await tester.tapOn(find.byTooltip('마이페이지'));
    await tester.tapOn(find.text('로그아웃'), scroll: true);

    // 비밀번호가 틀리면 못 들어가고, 맞으면 들어갑니다.
    await tester.tapOn(find.widgetWithText(FilledButton, '로그인'));
    await tester.type('아이디', username);
    await tester.type('비밀번호', 'wrong-password');
    await tester.tapOn(find.widgetWithText(FilledButton, '로그인'));
    await tester.see(find.textContaining('올바르지 않습니다'));
    await tester.type('비밀번호', password);
    await tester.tapOn(find.widgetWithText(FilledButton, '로그인'));
    await tester.see(find.text('로그아웃'), scroll: true);

    // 쓴 글을 열어 고치고 지웁니다.
    await tester.tapOn(find.byTooltip('게시판'));
    await tester.tapOn(find.text('앱 시험 게시판'));
    await tester.tapOn(_listed(title));
    await tester.tapOn(_box('수정'), scroll: true);
    await tester.type('내용', '고쳐 쓴 본문입니다.');
    await tester.tapOn(find.widgetWithText(FilledButton, '수정'));
    await tester.see(find.text('고쳐 쓴 본문입니다.'));
    await tester.tapOn(_box('삭제'), scroll: true);
    await tester.tapOn(find.widgetWithText(FilledButton, '삭제'));
    await tester.see(find.byTooltip('글쓰기'));
    await tester.gone(_listed(title));

    // 웹편집기 게시판: 새 글을 쓰면 폰의 웹뷰에 서버의 편집기가 진짜로 열립니다(열려야 "글쓰기"를
    // 누를 수 있음). 웹뷰 안의 글자는 여기서 칠 수 없어, 간단히 쓰기로 바꿔 씁니다.
    await tester.tapOn(find.byType(BackButton));
    await tester.tapOn(find.text('앱 편집기 게시판'));
    await tester.tapOn(find.byTooltip('글쓰기'));
    await tester.see(find.byWidgetPredicate((w) =>
        w is FilledButton &&
        w.enabled &&
        w.child is Text &&
        (w.child! as Text).data == '글쓰기'));
    // 편집기로 쓰던 제목은 바꿔도 그대로입니다.
    await tester.type('제목', '$title 편집기');
    await tester.tapOn(find.byTooltip('글쓰기 메뉴'));
    await tester.tapOn(find.text('간단히 쓰기'));
    await tester.type('내용', body);
    await tester.tapOn(find.widgetWithText(FilledButton, '글쓰기'));
    await tester.see(find.text(body, findRichText: true));
    await tester.see(find.textContaining('$title 편집기', findRichText: true));
  });
}

/// 글 아래의 네모 칸 버튼.
Finder _box(String name) =>
    find.byWidgetPredicate((w) => w is WordBox && w.word == name,
        description: '버튼 "$name"');

/// 목록의 글 제목. 뒤에 댓글 수가 붙고 글자 사이에 보이지 않는 글자가 있어 `find.text`로는 못 찾습니다.
Finder _listed(String title) => find.byWidgetPredicate(
    (w) =>
        w is Text &&
        (w.data ?? w.textSpan?.toPlainText() ?? '')
                .replaceAll(RegExp('[\u2060\uFFFC]'), '') ==
            title,
    description: '목록의 "$title"');

/// 화면 전환과 서버 답을 기다리며 누르고 씁니다. 30초 안에 안 되면 지금 화면의 글자를 알리고 실패합니다.
extension on WidgetTester {
  Future<void> _wait(bool Function() done, String what,
      [Future<void> Function()? retry]) async {
    final end = DateTime.now().add(const Duration(seconds: 30));
    while (!done()) {
      if (DateTime.now().isAfter(end)) {
        final texts = widgetList<Text>(find.byType(Text))
            .map((t) => t.data ?? t.textSpan?.toPlainText())
            .join(' | ');
        fail('$what\n지금 화면: $texts');
      }
      await retry?.call();
      await pump(const Duration(milliseconds: 100));
    }
    // 화면 전환 움직임이 끝나게.
    await pump(const Duration(milliseconds: 600));
  }

  /// 보일 때까지. [scroll]이면 누를 수 있는 자리에 올 때까지 목록을 내립니다. 그사이 위 칸이
  /// 늦게 채워져(예: 로그인 기록) 다시 밀려나면 또 내립니다.
  Future<void> see(Finder finder, {bool scroll = false}) async {
    final target = scroll ? finder.hitTestable() : finder;
    do {
      await _wait(() => target.evaluate().isNotEmpty, '없음: $finder', () async {
        final list = find.byWidgetPredicate((w) =>
            w is ListView ||
            w is SingleChildScrollView && w.scrollDirection == Axis.vertical);
        if (scroll && list.evaluate().isNotEmpty) {
          await drag(list.last, const Offset(0, -200), warnIfMissed: false);
        }
      });
    } while (target.evaluate().isEmpty);
  }

  Future<void> gone(Finder finder) =>
      _wait(() => finder.evaluate().isEmpty, '아직 있음: $finder');

  Future<void> tapOn(Finder finder, {bool scroll = false}) async {
    await see(finder, scroll: scroll);
    await tap(finder.first);
    await pump(const Duration(milliseconds: 100));
  }

  /// [label] 칸(글자 칸의 이름이나 안내 글)에 씁니다.
  Future<void> type(String label, String text) async {
    final field = find.ancestor(
        of: find.text(label, findRichText: true),
        matching: find.byType(TextField));
    await see(field);
    await ensureVisible(field.first);
    await enterText(field.first, text);
    await pump(const Duration(milliseconds: 100));
  }
}
