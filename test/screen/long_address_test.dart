import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/widgets/linked_text.dart';

/// 글과 댓글의 긴 주소: 휴대폰에서는 짧게 줄여 문장이 옆에 이어집니다(웹과 같음).
void main() {
  const address = 'https://n.news.naver.com/article/055/0001414544?sid=101';

  Future<double> widthOn(WidgetTester tester, double screen) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = Size(screen, 800);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: LinkedText(linkParts('문장 속 $address 링크')))));
    return tester.getSize(find.byType(LongAddress)).width;
  }

  testWidgets('휴대폰에서는 짧고 넓은 화면에서는 더 길다', (tester) async {
    expect(await widthOn(tester, 390), 224);
    expect(await widthOn(tester, 1000), greaterThan(224));
  });
}
