import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:worli_dairy/app/app.dart';
import 'package:worli_dairy/core/models/user_profile.dart';
import 'package:worli_dairy/core/repositories/local_dairy_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  testWidgets('Renders Dairy Delivery App login, logs into Consumer Home, and confirms logout',
      (WidgetTester tester) async {
    final repo = LocalDairyRepository();
    await tester.pumpWidget(DairyDelightApp(repository: repo));
    await tester.pump();
    expect(find.text('Morning Delivery • 5:00 – 7:00 AM'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 1500));
    await tester.pump(const Duration(milliseconds: 350));

    expect(find.text('Dairy Delivery App'), findsOneWidget);
    expect(find.text('Login with Phone'), findsOneWidget);
    expect(find.text('Quick Reviewer Test Logins (OTP: 123456)'), findsNothing);
    expect(find.textContaining('Terms & Conditions'), findsNothing);

    await tester.tap(find.text('Login with Phone'));
    await tester.pump();
    expect(find.text('Enter OTP'), findsOneWidget);
    expect(find.textContaining('Test OTP'), findsNothing);

    await tester.enterText(find.widgetWithText(TextField, 'Enter OTP'), '123456');
    await tester.tap(find.text('Verify OTP & Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));

    expect(find.textContaining('Good Morning, Yukthi!'), findsOneWidget);
    expect(find.text('Delivery Streak'), findsOneWidget);
    expect(find.text('Wallet Balance'), findsOneWidget);

    // Tap logout icon -> confirmation popup should appear
    await tester.tap(find.byTooltip('Logout'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Confirm Logout'), findsOneWidget);

    // Tap Cancel -> stays on Consumer Home
    await tester.tap(find.text('Cancel'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.textContaining('Good Morning, Yukthi!'), findsOneWidget);

    // Tap logout icon again and confirm Logout -> returns to LoginPage
    await tester.tap(find.byTooltip('Logout'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Logout'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Login with Phone'), findsOneWidget);

    // Log in as Admin and verify AppBar Tomorrow's Demand button opens cleanly
    await tester.tap(find.text('Admin'));
    await tester.pump();
    await tester.tap(find.text('Login'));
    await tester.pump();
    await tester.enterText(find.widgetWithText(TextField, 'Enter OTP'), '123456');
    await tester.tap(find.text('Verify OTP & Continue'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Admin Panel'), findsOneWidget);

    await tester.tap(find.byTooltip("Tomorrow's Demand"));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.text('Procurement & Packing Sheet'), findsOneWidget);
  });

  testWidgets('Opens directly into logged-in role without flashing LoginPage',
      (WidgetTester tester) async {
    final repo = LocalDairyRepository();
    const cachedUser = UserProfile(
      uid: 'cust_1',
      name: 'Yukthi Achar',
      phone: '+919800000001',
      role: UserRole.consumer,
      walletBalance: 420,
      streakCount: 30,
    );

    await tester.pumpWidget(
      DairyDelightApp(
        repository: repo,
        initialUser: cachedUser,
        splashDuration: Duration.zero,
      ),
    );
    await tester.pump();

    expect(find.text('Login with Phone'), findsNothing);
    expect(find.textContaining('Good Morning, Yukthi!'), findsOneWidget);
  });
}
