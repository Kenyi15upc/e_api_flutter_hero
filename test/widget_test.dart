import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:e_api_flutter_hero/main.dart';

void main() {
  testWidgets('SuperComicsApp smoke test', (WidgetTester tester) async {
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const SuperComicsApp());
    await tester.pumpAndSettle();

    expect(find.text('SuperComicsApp'), findsOneWidget);
  });
}
