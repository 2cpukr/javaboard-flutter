import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/board/read_posts.dart';
import 'package:javaboard_app/message/messages_screen.dart';

import '../support/fake_server.dart';
import '../support/main_screens.dart';

/// 글자 대비는 그린 점의 색으로 재므로, 글자가 꽉 찬 네모인 테스트 기본 글꼴로 봅니다
/// (진짜 글꼴이면 글자 가장자리의 흐린 점을 재어 늘 실패함).
void main() {
  for (final MapEntry(key: name, value: screen) in mainScreens.entries) {
    testWidgets('$name: 누르는 곳에 이름이 있고, 글자 대비가 충분하다', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await show(tester, screen(await FakeServer().session()));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      handle.dispose();
    });

    testWidgets('$name: 누르는 곳이 48 이상이다', (tester) async {
      phone(tester);
      final handle = tester.ensureSemantics();
      await show(tester, screen(await FakeServer().session()));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      handle.dispose();
    });
  }

  testWidgets('쪽지함: 글자를 키운 폰에서도 탭 이름과 고른 수가 잘리지 않는다', (tester) async {
    final session = await sessionWith({
      'GET /api/v1/messages': {
        'rows': [
          {'id': 1, 'title': '제목', 'counterpart': '철수', 'received': true}
        ],
        'unread': 12,
      }
    });
    // 이 글꼴은 숫자와 빈칸도 한글만큼 넓어, 키우지 않아도 진짜 글꼴을 1.3배로 키운 폭과 비슷합니다.
    // 그때까지는 줄이지도 않습니다.
    for (final (scale, smallest) in [(1.0, 1.0), (2.0, 0.5)]) {
      phone(tester, size: const Size(360, 640), textScale: scale);
      await show(tester, MessagesScreen(key: UniqueKey(), session: session));
      void whole(String text) {
        final shown =
            find.descendant(of: find.byType(AppBar), matching: find.text(text));
        final letters = tester.renderObject<RenderParagraph>(
            find.descendant(of: shown, matching: find.byType(RichText)));
        expect(letters.didExceedMaxLines, isFalse, reason: text);
        expect(tester.getRect(shown).width / letters.size.width,
            greaterThanOrEqualTo(smallest),
            reason: text);
      }

      ['받은 쪽지', '보낸 쪽지', '보관함'].forEach(whole);
      await tester.tap(find.byTooltip('여러 개 고르기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('모두'));
      await tester.pumpAndSettle();
      whole('1');
    }
  });

  testWidgets('쪽지함에서 고르는 중: 줄마다 제목까지 읽어 주는 네모이고, 누르는 곳이 48 이상이다',
      (tester) async {
    phone(tester);
    final handle = tester.ensureSemantics();
    await show(tester, mainScreens['쪽지함']!(await FakeServer().session()));
    await tester.tap(find.byTooltip('여러 개 고르기'));
    await tester.pumpAndSettle();
    await tester.tap(findTitle('글 제목 2'));
    await tester.pumpAndSettle();
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(textContrastGuideline));
    expect(
        tester.getSemantics(findTitle('글 제목 2')),
        isSemantics(
            label: '글 제목 2\n사진 있음\n안 읽음\n아주아주긴닉네임회원2   12-21 10:00',
            hasCheckedState: true,
            isChecked: true,
            hasTapAction: true));
    handle.dispose();
  });

  double contrast(Color a, Color b) {
    final light = a.computeLuminance(), dark = b.computeLuminance();
    return (max(light, dark) + 0.05) / (min(light, dark) + 0.05);
  }

  testWidgets('읽은 글: 연한 제목이 더 연해지지 않고, 새 댓글 수는 댓글 수와 같은 모양이다', (tester) async {
    phone(tester);
    ReadPosts.store = MemoryReadPostStore({1: (comments: 9, last: 1)});
    addTearDown(() => ReadPosts.store = MemoryReadPostStore());
    await show(tester, mainScreens['글 목록']!(await FakeServer().session()));
    final paper = Theme.of(tester.element(find.text('+3'))).colorScheme.surface;
    Color of(Finder text) => tester.widget<Text>(text).style!.color!;

    // 연한 제목은 사용자가 고른 모양이라 일반 글자 기준(4.5)보다 낮습니다.
    // 지금(2.6)보다 더 연해지는 것만 막습니다.
    final title = Color.alphaBlend(of(findTitle('글 제목 1')), paper);
    expect(contrast(title, paper), greaterThanOrEqualTo(2.5));
    expect(tester.widget<Text>(find.text('+3')).style,
        tester.widget<Text>(find.text('[12]').first).style);
  });
}
