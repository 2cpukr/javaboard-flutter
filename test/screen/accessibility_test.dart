import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/read_posts.dart';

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
    final title = Color.alphaBlend(of(find.text('글 제목 1')), paper);
    expect(contrast(title, paper), greaterThanOrEqualTo(2.5));
    expect(tester.widget<Text>(find.text('+3')).style,
        tester.widget<Text>(find.text('12').first).style);
  });
}
