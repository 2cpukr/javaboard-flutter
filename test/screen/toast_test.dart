import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/javaboard_app.dart';
import 'package:javaboard_app/photo/upload_toast.dart';
import 'package:javaboard_app/widgets/toast.dart';

/// 짧은 알림: 어느 사이트 앱의 테마에서도 웹과 같은 상자로, 글자만큼만 넓게 보입니다.
void main() {
  Future<Rect> shown(WidgetTester tester, String text) async {
    tester.view.physicalSize = const Size(360, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(
        theme: JavaboardConfig(
                theme: ThemeData(colorSchemeSeed: const Color(0xFF1D4ED8)))
            .themeOrDefault,
        home: Scaffold(body: Builder(builder: (c) {
          context = c;
          return const SizedBox.expand();
        }))));
    toast(context, text);
    await tester.pumpAndSettle();
    final box = find
        .descendant(of: find.byType(SnackBar), matching: find.byType(Material))
        .first;
    expect(tester.widget<Material>(box).color, noticeColor);
    expect(tester.takeException(), isNull);
    return tester.getRect(box);
  }

  testWidgets('짧은 글은 글자만큼만 넓은 상자를 가운데에', (tester) async {
    final box = await shown(tester, '복사했습니다.');
    expect(box.width, lessThan(200));
    expect(box.center.dx, closeTo(180, 1));
    expect(tester.getSize(find.text('복사했습니다.')).height, lessThan(30));
  });

  testWidgets('긴 글은 화면 안에서 줄을 바꾼다', (tester) async {
    final text = '긴 알림은 줄을 바꿔서 끝까지 다 보여야 합니다. ' * 3;
    final box = await shown(tester, text);
    expect(box.left, greaterThanOrEqualTo(16));
    expect(box.right, lessThanOrEqualTo(344));
    expect(tester.getSize(find.text(text)).height, greaterThan(40));
  });

  testWidgets('사이트 앱이 테마로 바꾼 색은 올리는 중 알림에도 쓰인다', (tester) async {
    const paper = Color(0xFFF5F7FA);
    const ink = Color(0xFF1A2333);
    late BuildContext context;
    await tester.pumpWidget(MaterialApp(
        theme: const JavaboardConfig().themeOrDefault.copyWith(
            snackBarTheme: const SnackBarThemeData(
                backgroundColor: paper,
                contentTextStyle: TextStyle(color: ink))),
        home: Scaffold(body: Builder(builder: (c) {
          context = c;
          return const SizedBox.expand();
        }))));
    final toast = UploadToast.show(context)..update(40, 100);
    await tester.pump();
    final text = find.textContaining('파일 올리는 중 40%');
    expect(tester.widget<Text>(text).style!.color, ink);
    expect(
        tester
            .widget<Material>(
                find.ancestor(of: text, matching: find.byType(Material)).first)
            .color,
        paper);
    toast.close();
  });
}
