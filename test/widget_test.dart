import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:provider/provider.dart';
import 'package:swifty_protein/core/services/auth_service.dart';
import 'package:swifty_protein/core/services/pbkdf2.dart';
import 'package:swifty_protein/main.dart';
import 'package:swifty_protein/providers/auth_provider.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
    SharedPreferences.setMockInitialValues({});
    // Fake-async widget tests cannot wait on another isolate.
    AuthService.deriveKey = (p, s, i, l) async => pbkdf2Sha256(p, s, i, l);
    AuthProvider.isWeb = false;
  });

  /// Lets taps, async work and page transitions finish. Not pumpAndSettle:
  /// the ligand list reads its asset with real I/O, which fake-async tests
  /// never complete, so its loading spinner would never settle.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  void sendToBackground(WidgetTester tester) {
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  /// Launches the app, waits out the splash and creates an account.
  Future<void> launchAndRegister(WidgetTester tester) async {
    await tester.pumpWidget(const MolFinderApp());
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump();

    await tester.tap(find.text('Create Account'));
    await tester.pump();
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'chemist1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'protein2026',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm Password'),
      'protein2026',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await settle(tester);
  }

  bool isAuthenticated(WidgetTester tester) => Provider.of<AuthProvider>(
    tester.element(find.byType(AuthGate)),
    listen: false,
  ).isAuthenticated;

  testWidgets('Splash, account creation and lock on background', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MolFinderApp());

    expect(find.text('Mol Finder'), findsOneWidget);
    expect(find.text('Loading ligands...'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump();

    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Username'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);

    await tester.tap(find.text('Create Account'));
    await tester.pump();
    expect(find.text('Confirm Password'), findsOneWidget);

    // Weak passwords are rejected.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Username'),
      'chemist1',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'weak',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm Password'),
      'weak',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await tester.pump();
    expect(
      find.text('Password must be at least 6 characters.'),
      findsOneWidget,
    );

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'protein2026',
    );
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Confirm Password'),
      'protein2026',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Create Account'));
    await settle(tester);

    // Signed in: the ligand list and its search bar are shown.
    expect(find.byType(TextField), findsOneWidget);

    sendToBackground(tester);
    await tester.pump();

    expect(find.text('Sign In'), findsWidgets);
    expect(find.text('Username'), findsOneWidget);
  });

  testWidgets('Locking removes pages pushed over the list', (
    WidgetTester tester,
  ) async {
    await launchAndRegister(tester);

    // Stand-in for the 3D view, pushed the same way the list pushes it.
    final navigator = tester.state<NavigatorState>(find.byType(Navigator).last);
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('SECRET MOLECULE')),
      ),
    );
    await settle(tester);
    expect(find.text('SECRET MOLECULE'), findsOneWidget);

    sendToBackground(tester);
    await settle(tester);

    expect(find.text('SECRET MOLECULE'), findsNothing);
    expect(find.text('Username'), findsOneWidget);

    // Signing back in starts from the list, not the old page.
    await tester.enterText(
      find.widgetWithText(TextFormField, 'Password'),
      'protein2026',
    );
    await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
    await settle(tester);
    expect(find.text('SECRET MOLECULE'), findsNothing);
    expect(find.byType(TextField), findsOneWidget);
  });

  testWidgets('Opening the share sheet does not lock the app', (
    WidgetTester tester,
  ) async {
    await launchAndRegister(tester);
    final auth = Provider.of<AuthProvider>(
      tester.element(find.byType(AuthGate)),
      listen: false,
    );

    await auth.withoutAutoLock(() async => sendToBackground(tester));
    await tester.pump();
    expect(isAuthenticated(tester), isTrue);

    // Once the share sheet is closed, backgrounding locks again.
    sendToBackground(tester);
    await tester.pump();
    expect(isAuthenticated(tester), isFalse);
  });

  group('web build', () {
    setUp(() => AuthProvider.isWeb = true);

    Future<void> launchToLogin(WidgetTester tester) async {
      await tester.pumpWidget(const MolFinderApp());
      await tester.pump(const Duration(milliseconds: 2300));
      await tester.pump();
    }

    testWidgets('the login screen fits a narrow phone', (tester) async {
      // 360 px wide: most small Android phones. Overflows fail the test.
      tester.view.physicalSize = const Size(1080, 2220);
      tester.view.devicePixelRatio = 3;
      addTearDown(tester.view.reset);
      await launchToLogin(tester);
      await tester.tap(find.text('Create Account'));
      await settle(tester);
      expect(tester.takeException(), isNull);
    });

    testWidgets('visitors can continue as guest', (WidgetTester tester) async {
      await launchToLogin(tester);
      expect(find.textContaining('Biometrics'), findsNothing);

      await tester.tap(find.text('Try as guest'));
      await settle(tester);
      expect(isAuthenticated(tester), isTrue);
      expect(find.byType(TextField), findsOneWidget); // the ligand search
    });

    testWidgets('losing focus does not lock; hiding the tab does', (
      WidgetTester tester,
    ) async {
      await launchToLogin(tester);
      await tester.tap(find.text('Try as guest'));
      await settle(tester);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(isAuthenticated(tester), isTrue);

      sendToBackground(tester);
      await tester.pump();
      expect(isAuthenticated(tester), isFalse);
    });
  });

  testWidgets('mobile builds offer no guest access', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const MolFinderApp());
    await tester.pump(const Duration(milliseconds: 2300));
    await tester.pump();
    expect(find.text('Try as guest'), findsNothing);
  });
}
