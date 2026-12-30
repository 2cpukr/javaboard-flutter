import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/giveaway/giveaway_form_screen.dart';

void main() {
  for (final method in ['FIRST_COME', 'RANDOM', 'LADDER']) {
    for (final scale in [1.0, 1.6, 2.0]) {
      testWidgets('추첨 넣기: 작은 폰에서도 넘치지 않는다($method, 글자 $scale배)',
          (tester) async {
        tester.view.physicalSize = const Size(720, 1280);
        tester.view.devicePixelRatio = 2;
        tester.platformDispatcher.textScaleFactorTestValue = scale;
        addTearDown(tester.view.reset);
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await tester.pumpWidget(MaterialApp(
            home: GiveawayFormScreen(api: _NoApi(), limits: const {
          'maxWinners': 100,
          'pointsOn': true,
          'feePercent': 20,
          'maxCost': 10000
        }, form: {
          'method': method,
          'winners': 3,
          'endsAt': '2030-01-02T18:30',
          'minPoints': 1000000,
        })));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        await tester.drag(find.byType(ListView), const Offset(0, -2000));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }
  }
}

class _NoApi implements ApiClient {
  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}
