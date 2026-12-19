import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:swifty_protein/core/constants/residue_codes.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/providers/auth_provider.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/views/molecule_viewer/molecule_viewer.dart';
import 'package:swifty_protein/views/molecule_viewer/viewer_controller.dart';
import 'package:swifty_protein/views/molecule_viewer/widgets/selection_card.dart';
import 'package:swifty_protein/views/molecule_viewer/widgets/sequence_bar.dart';

Molecule load(String id) =>
    StructureParser.parse(File('test/fixtures/$id.cif').readAsStringSync());

String sequence(Molecule m, String chain) => m.chains
    .firstWhere((c) => c.id == chain)
    .residues
    .map((r) => ResidueCodes.oneLetter(r.name))
    .join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  test('one-letter sequences match the published ones', () {
    // Crambin (UniProt P01542), all 46 residues.
    expect(
      sequence(load('1CRN'), 'A'),
      'TTCCPSIVARSNFNVCRLPGTPEAICATYTGCIIIPGATCPGDYAN',
    );
    // The Dickerson–Drew dodecamer.
    expect(sequence(load('1BNA'), 'A'), 'CGCGAATTCGCG');
    // HIV-1 protease starts PQITLWQRPLVTIKIGGQLKEALLDTGADDTV...
    expect(
      sequence(load('1HSG'), 'A'),
      startsWith('PQITLWQRPLVTIKIGGQLKEALLDTGADDTV'),
    );
    expect(ResidueCodes.oneLetter('MSE'), 'M');
    expect(ResidueCodes.oneLetter('XYZ'), 'X');
  });

  test('the bar and the 3D view use the same colors', () {
    final m = load('1HSG');
    for (final mode in ColorMode.values) {
      final palette = ResiduePalette(m, mode);
      final scene = SceneComposer.compose(
        m,
        ViewOptions(representation: Representation.spacefill, colorMode: mode),
      );
      // Spacefill paints every atom in its residue's color (except in
      // element mode), so each palette color must be in the scene's.
      if (mode == ColorMode.element) continue;
      for (final r in m.chains.first.residues.take(20)) {
        expect(scene.palette, contains(palette.residue(r)), reason: '$mode');
      }
    }
  });

  group('in the viewer', () {
    final hsg = load('1HSG');

    Future<ViewerController> pumpViewer(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1080, 2200);
      tester.view.devicePixelRatio = 2.5;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider(
          create: (_) => AuthProvider(),
          child: MaterialApp(home: MoleculeViewer(molecule: hsg)),
        ),
      );
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 300)),
      );
      await tester.pump();
      final painter = tester
          .widgetList<CustomPaint>(find.byType(CustomPaint))
          .map((c) => c.painter)
          .whereType<ScenePainter>()
          .first;
      return painter.controller;
    }

    testWidgets('tapping a letter selects that residue', (tester) async {
      final semantics = tester.ensureSemantics();
      final controller = await pumpViewer(tester);
      expect(find.byType(SequenceBar), findsOneWidget);
      expect(find.text('A'), findsWidgets); // chain header and alanines

      // The first residue of chain A is Pro1.
      await tester.tap(find.bySemanticsLabel('PRO 1, chain A'));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(controller.selectedResidue?.name, 'PRO');
      expect(controller.selectedResidue?.number, '1');
      expect(find.byType(SelectionCard), findsOneWidget);

      // Again: deselects.
      await tester.tap(find.bySemanticsLabel('PRO 1, chain A'));
      await tester.pump(const Duration(seconds: 1));
      expect(controller.selectedResidue, isNull);
      semantics.dispose();
    });

    testWidgets('selecting in 3D scrolls the bar to the residue', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      final controller = await pumpViewer(tester);
      final scrollable = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(SequenceBar),
          matching: find.byType(Scrollable),
        ),
      );
      expect(scrollable.position.pixels, 0);

      final far = hsg.chains.firstWhere((c) => c.id == 'B').residues[50];
      controller.selectResidue(far);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(scrollable.position.pixels, greaterThan(1000));
      expect(
        find.bySemanticsLabel('${far.name} ${far.number}, chain B'),
        findsOneWidget,
      );
      semantics.dispose();
    });

    testWidgets('can be hidden from the menu', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpViewer(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text('Sequence'));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(SequenceBar), findsNothing);
      semantics.dispose();
    });
  });
}
