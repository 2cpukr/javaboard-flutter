import 'package:flutter_test/flutter_test.dart';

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
}
