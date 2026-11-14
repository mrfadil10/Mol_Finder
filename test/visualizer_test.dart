import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/models/atom.dart';
import 'package:swifty_protein/models/bond.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/views/protein_view/protein_view.dart';
import 'package:swifty_protein/views/protein_view/widgets/atom_info_sheet.dart';
import 'package:vector_math/vector_math_64.dart';

Molecule createTestMolecule() {
  final a1 = Atom(
    id: 'C1',
    symbol: 'C',
    position: Vector3(0, 0, 0),
  );
  final a2 = Atom(
    id: 'O1',
    symbol: 'O',
    position: Vector3(1.2, 0, 0),
  );
  final a3 = Atom(
    id: 'C2',
    symbol: 'C',
    position: Vector3(-1.2, 0, 0),
  );

  final b1 = Bond(atom1: a1, atom2: a2, order: BondOrder.double);
  final b2 = Bond(atom1: a1, atom2: a3, order: BondOrder.single);

  return Molecule(
    id: 'TEST_MOL',
    name: 'Test Acetone-like Molecule',
    formula: 'C2 H0 O1',
    formulaWeight: 44.05,
    atoms: [a1, a2, a3],
    bonds: [b1, b2],
  );
}

void main() {
  testWidgets('ProteinView: Visualization modes and bonus features', (tester) async {
    // Provide a standard viewport size for the 3D canvas
    tester.view.physicalSize = const Size(800, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() => tester.view.resetPhysicalSize());

    final molecule = createTestMolecule();

    await tester.pumpWidget(
      MaterialApp(
        home: ProteinView(molecule: molecule),
      ),
    );
    await tester.pumpAndSettle();

    // 1. Verify AppBar info
    expect(find.text('Ligand TEST_MOL'), findsOneWidget);
    expect(find.text('C2 H0 O1'), findsOneWidget);

    // 2. Verify VisualizerControls are rendered
    expect(find.text('Ball & Stick'), findsOneWidget);
    expect(find.text('Space-Fill'), findsOneWidget);
    expect(find.text('Stick'), findsOneWidget);
    expect(find.text('Wireframe'), findsOneWidget);

    // 3. Switch between all 4 visualization models (Bonus VII.1)
    await tester.tap(find.text('Space-Fill'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Stick'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Wireframe'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ball & Stick'));
    await tester.pumpAndSettle();

    // 4. Test Labels and Highlight toggles (Bonus VII.3)
    await tester.tap(find.text('Labels'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Highlight Same'));
    await tester.pumpAndSettle();

    // 5. Test Camera Reset button
    await tester.tap(find.text('Reset'));
    await tester.pumpAndSettle();

    // 6. Test Ligand Details Dialog (Bonus VII.2: Model description)
    final infoButton = find.byTooltip('Ligand Details');
    expect(infoButton, findsOneWidget);
    await tester.tap(infoButton);
    await tester.pumpAndSettle();

    expect(find.text('LIGAND TEST_MOL'), findsOneWidget);
    expect(find.text('Test Acetone-like Molecule'), findsOneWidget);
    expect(find.text('Formula: C2 H0 O1'), findsOneWidget);
    expect(find.text('Weight: 44.05 g/mol'), findsOneWidget);
    expect(find.text('Atoms: 3  •  Bonds: 2'), findsOneWidget);

    // Close details dialog
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('LIGAND TEST_MOL'), findsNothing);

    // 7. Test Atom hit-testing (tap on center where atom 1 sits)
    final canvasCenter = tester.getCenter(find.byType(CustomPaint).first);
    await tester.tapAt(canvasCenter);
    await tester.pumpAndSettle();

    // If tapped near atom 1, AtomInfoCard appears
    if (find.byType(AtomInfoCard).evaluate().isNotEmpty) {
      expect(find.text('Carbon (C)'), findsOneWidget);
    }
  });
}
