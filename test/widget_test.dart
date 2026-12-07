import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worli_dairy/app/app.dart';
import 'package:worli_dairy/core/repositories/local_dairy_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Renders DairyDelight login and logs into Consumer Home',
      (WidgetTester tester) async {
    final repo = LocalDairyRepository();
    await tester.pumpWidget(DairyDelightApp(repository: repo));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('DairyDelight'), findsOneWidget);
    expect(find.text('Login with Phone'), findsOneWidget);

    await tester.tap(find.text('Consumer (Active)'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Good Morning, Yukthi!'), findsOneWidget);
    expect(find.text('Delivery Streak'), findsOneWidget);
    expect(find.text('Wallet Balance'), findsOneWidget);
  });
}
