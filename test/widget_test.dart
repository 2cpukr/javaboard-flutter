import 'package:flutter_test/flutter_test.dart';
import 'package:javaboard_app/api/api_client.dart';
import 'package:javaboard_app/main.dart';

void main() {
  testWidgets('첫 화면이 뜬다', (tester) async {
    await tester.pumpWidget(
      JavaboardApp(api: ApiClient(baseUrl: 'http://localhost')),
    );
    expect(find.text('javaboard'), findsOneWidget);
  });
}
