import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('VI.1 & VI.2: Splash Screen, Account Creation, Login, and Background Lock',
      (WidgetTester tester) async {
    // 1. Launch App -> displays Splash Screen (VI.1)
    await tester.pumpWidget(const SwiftyProteinApp());

    expect(find.text('Swifty Protein'), findsOneWidget);
    expect(find.text('Loading ligands...'), findsOneWidget);

    // Fast-forward 2.2 seconds (VI.1: visible for at least 1-2 seconds)
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump();

    // 2. Login View is displayed (VI.2)
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Create Account'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    // 3. Switch to 'Create Account' mode (VI.2)
    await tester.tap(find.text('Create Account'));
    await tester.pump();

    expect(find.text('Confirm Password'), findsOneWidget);

    // Test password security validation (min 6 chars, alphanumeric)
    await tester.enterText(find.widgetWithText(TextFormField, 'Username'), 'chemist1');
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'weak');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm Password'), 'weak');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();

    // Validation error must appear
    expect(find.text('Password must be at least 6 characters.'), findsOneWidget);

    // Now enter valid password meeting security criteria
    await tester.enterText(find.widgetWithText(TextFormField, 'Password'), 'protein2026');
    await tester.enterText(find.widgetWithText(TextFormField, 'Confirm Password'), 'protein2026');
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pumpAndSettle();

    // Account created and user logged in -> Protein List View is now displayed (VI.3)
    expect(find.byType(TextField), findsOneWidget); // Real-time search bar

    // 4. Test Security Requirement (VI.2):
    // App backgrounded (resumed -> inactive -> hidden -> paused)
    // and then brought back to foreground (paused -> hidden -> inactive -> resumed)
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();

    // Even if previously authenticated, app MUST lock and show Login View immediately
    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}
