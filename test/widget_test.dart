import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/main.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets(
      'VI.1 & VI.2: Launch Screen, Account Creation, Login, and Background Lock',
      (WidgetTester tester) async {
    // 1. Launch App -> displays Launch Screen (01 · Launch, VI.1)
    await tester.pumpWidget(const SwiftyProteinApp());

    expect(find.text('SWIFTY PROTEIN'), findsOneWidget);
    expect(find.text('Small molecules.\nBig discoveries.'), findsOneWidget);
    expect(find.text('Explore the building blocks of life.'), findsOneWidget);
    expect(find.text('MOLECULAR EXPLORER'), findsOneWidget);

    // Fast-forward 2.2 seconds (VI.1: visible for at least 1-2 seconds)
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pumpAndSettle();

    // 2. Login View is displayed (02 · Log in, VI.2)
    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    // 3. Switch to 'Create account' mode (03 · Create account, VI.2)
    final toggleButton = find.byKey(const Key('toggle_auth_mode_button'));
    await tester.ensureVisible(toggleButton);
    await tester.tap(toggleButton);
    await tester.pumpAndSettle();

    expect(find.text('Create your account'), findsOneWidget);
    expect(find.text('Confirm password'), findsOneWidget);

    final usernameField = find.byKey(const Key('username_field'));
    final passwordField = find.byKey(const Key('password_field'));
    final confirmPasswordField =
        find.byKey(const Key('confirm_password_field'));
    final submitButton = find.byKey(const Key('auth_submit_button'));

    // Test password security validation (min 6 chars, alphanumeric)
    await tester.enterText(usernameField, 'chemist1');
    await tester.enterText(passwordField, 'weak');
    await tester.enterText(confirmPasswordField, 'weak');
    await tester.ensureVisible(submitButton);
    await tester.tap(submitButton);
    await tester.pump();

    // Validation error must appear
    expect(
      find.text('Password must be at least 6 characters.'),
      findsOneWidget,
    );

    // Now enter valid password meeting security criteria
    await tester.enterText(passwordField, 'protein2026');
    await tester.enterText(confirmPasswordField, 'protein2026');
    await tester.pumpAndSettle();
    await tester.ensureVisible(submitButton);
    await tester.pumpAndSettle();
    await tester.tap(submitButton);
    await tester.pumpAndSettle();

    // Account created and user logged in -> Ligand Library View is displayed (04 · Ligand library, VI.3)
    expect(find.text('Your molecular library'), findsOneWidget);
    expect(find.byType(TextField), findsOneWidget); // Real-time search bar

    // 4. Test Security Requirement (VI.2):
    // App backgrounded and then brought back to foreground
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    // Even if previously authenticated, app MUST lock and show Login View immediately
    expect(find.text('Welcome back.'), findsOneWidget);
    expect(find.text('Log in'), findsOneWidget);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
  });
}
