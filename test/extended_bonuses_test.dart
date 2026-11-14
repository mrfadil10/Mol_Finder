import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/preferences_service.dart';
import 'package:swifty_protein/models/atom.dart';
import 'package:swifty_protein/models/bond.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/views/onboarding/onboarding_view.dart';
import 'package:swifty_protein/views/protein_view/render/camera.dart';
import 'package:swifty_protein/views/protein_view/render/projection.dart';
import 'package:swifty_protein/views/protein_view/widgets/bond_info_sheet.dart';
import 'package:swifty_protein/views/protein_view/widgets/molecule_painter.dart';
import 'package:swifty_protein/views/settings/settings_view.dart';
import 'package:vector_math/vector_math_64.dart';

Molecule createDummyMolecule() {
  final a1 = Atom(id: 'C1', symbol: 'C', position: Vector3(0, 0, 0));
  final a2 = Atom(id: 'O1', symbol: 'O', position: Vector3(1.5, 0, 0));
  final b1 = Bond(atom1: a1, atom2: a2, order: BondOrder.double);

  return Molecule(
    id: 'DUMMY',
    name: 'Dummy Molecule',
    formula: 'C1 O1',
    atoms: [a1, a2],
    bonds: [b1],
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('Bonus VII.2: Settings View loads and updates preferences', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SettingsView()),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Settings & Preferences'), findsOneWidget);
    expect(find.text('Face ID / Touch ID'), findsOneWidget);
    expect(find.text('Default Molecular Model'), findsOneWidget);
    expect(find.text('Turntable Auto-Rotation'), findsOneWidget);
    expect(find.text('Offline Molecule Cache'), findsOneWidget);
    expect(find.text('Replay App Onboarding'), findsOneWidget);

    // Toggle auto-rotate switch
    final switchFinder = find.byKey(const Key('auto_rotate_switch'));
    expect(switchFinder, findsOneWidget);
    await tester.tap(switchFinder);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));

    final isAutoRot = await PreferencesService.isAutoRotateEnabled();
    expect(isAutoRot, true);
  });

  testWidgets('Bonus VII.2: Onboarding View slides and complete flow', (tester) async {
    bool onDoneCalled = false;

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingView(onDone: () => onDoneCalled = true),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Molecular Explorer'), findsOneWidget);

    // Advance to next slide
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Interactive 3D Engine'), findsOneWidget);

    // Advance to final slide
    await tester.tap(find.text('Continue'));
    await tester.pumpAndSettle();
    expect(find.text('Multiple Models & Sharing'), findsOneWidget);

    // Tap Get Started to complete
    await tester.tap(find.text('Get Started'));
    await tester.pumpAndSettle();

    expect(onDoneCalled, true);
    final hasSeen = await PreferencesService.hasSeenOnboarding();
    expect(hasSeen, true);
  });

  testWidgets('Bonus VII.5: Favorites System storage persistence', (tester) async {
    expect(await PreferencesService.isFavorite('HEM'), false);

    await PreferencesService.toggleFavorite('HEM');
    expect(await PreferencesService.isFavorite('HEM'), true);

    final favs = await PreferencesService.getFavorites();
    expect(favs.contains('HEM'), true);

    await PreferencesService.toggleFavorite('HEM');
    expect(await PreferencesService.isFavorite('HEM'), false);
  });

  testWidgets('Bonus VII.3: Bond Info Sheet and hit testing', (tester) async {
    final mol = createDummyMolecule();
    final bond = mol.bonds.first;
    bool dismissed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: BondInfoCard(
            bond: bond,
            onDismiss: () => dismissed = true,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('Bond: C - O'), findsOneWidget);
    expect(find.text('Double'), findsOneWidget);
    expect(find.text('Length: 1.500 Å'), findsOneWidget);

    await tester.tap(find.byIcon(Icons.close));
    await tester.pumpAndSettle();
    expect(dismissed, true);

    // Test Painter hitTestBond
    final camera = OrbitCamera();
    camera.reset(mol.centerOfMass, mol.boundingRadius);
    final painter = MoleculePainter(
      molecule: mol,
      camera: camera,
      mode: VisualizationMode.ballAndStick,
    );

    // Build canvas projection
    const size = Size(400, 400);
    final recorder = Canvas(PictureRecorder());
    painter.paint(recorder, size);

    // Center of screen where bond sits
    final center = const Offset(200, 200);
    final hitBond = painter.hitTestBond(center);
    expect(hitBond, isNotNull);
  });
}
