import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/providers/auth_provider.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/views/molecule_viewer/molecule_viewer.dart';
import 'package:swifty_protein/views/molecule_viewer/viewer_controller.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({}));

  final molecule = StructureParser.parse(
    File('test/fixtures/1HSG.cif').readAsStringSync(),
  );

  Future<void> pumpViewer(WidgetTester tester) async {
    tester.view.physicalSize = const Size(1080, 2200);
    tester.view.devicePixelRatio = 2.5;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => AuthProvider(),
        child: MaterialApp(home: MoleculeViewer(molecule: molecule)),
      ),
    );
    // The sprite atlas renders an image: real async work.
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 500)),
    );
    await tester.pump();
  }

  Future<void> chooseMenuItem(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip('More'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text(label).last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  ViewerController controllerOf(WidgetTester tester) =>
      (tester
                  .widget<CustomPaint>(
                    find
                        .descendant(
                          of: find.byType(MoleculeViewer),
                          matching: find.byType(CustomPaint),
                        )
                        .first,
                  )
                  .painter!
              as ScenePainter)
          .controller;

  testWidgets('shows the entry and switches display styles', (tester) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    expect(controller.isReady, isTrue);
    expect(find.text('1HSG'), findsOneWidget);
    expect(controller.options.representation, Representation.cartoon);

    await tester.tap(find.text('Spacefill'));
    await tester.pump();
    expect(controller.options.representation, Representation.spacefill);

    await tester.tap(find.text('Structure'));
    await tester.pump();
    expect(controller.options.colorMode, ColorMode.secondaryStructure);
  });

  testWidgets('focusing the ligand flies the camera to it', (tester) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    final before = controller.camera.distance;

    await tester.tap(find.textContaining('MK1'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(controller.options.focusLigand?.name, 'MK1');
    expect(controller.camera.distance, lessThan(before));
    final (center, _) = SceneComposer.focusFrame(molecule.ligands.single);
    expect(controller.camera.target.distanceTo(center), lessThan(0.01));
  });

  testWidgets('classic renderer forces ball-and-stick', (tester) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    controller.renderer = RendererMode.classic;
    await tester.pump();
    expect(controller.options.representation, Representation.ballAndStick);
    expect(controller.lastStats.drawCalls, greaterThan(1000));
  });

  testWidgets('a flick keeps the molecule turning, then it settles', (
    tester,
  ) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    final canvas = find.byType(MoleculeViewer);

    await tester.fling(canvas, const Offset(250, 0), 1500);
    final released = controller.camera.orientation.clone();
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(
      controller.camera.orientation.w,
      isNot(closeTo(released.w, 1e-6)),
      reason: 'still turning after release',
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(milliseconds: 100));
    final settled = controller.camera.orientation.clone();
    await tester.pump(const Duration(milliseconds: 200));
    expect(controller.camera.orientation.w, closeTo(settled.w, 1e-9));
  });

  testWidgets('auto-rotate spins until switched off', (tester) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);

    await chooseMenuItem(tester, 'Auto-rotate');
    final start = controller.camera.orientation.clone();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.camera.orientation.w, isNot(closeTo(start.w, 1e-6)));

    await chooseMenuItem(tester, 'Auto-rotate');
    final stopped = controller.camera.orientation.clone();
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.camera.orientation.w, closeTo(stopped.w, 1e-9));
  });

  testWidgets('measure mode: taps pick atoms, values show and can be kept', (
    tester,
  ) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    await tester.tap(find.text('Ball & stick'));
    await tester.pump();
    await tester.tap(find.byTooltip('Measure'));
    await tester.pump();
    expect(find.text('Tap an atom to start measuring'), findsOneWidget);

    // Tap wherever an atom is on screen, as a user would.
    final paintFinder = find
        .descendant(
          of: find.byType(MoleculeViewer),
          matching: find.byType(CustomPaint),
        )
        .first;
    final box = tester.getSize(paintFinder);
    Offset? atomSpot(Set<Object> exclude) {
      for (var y = 200.0; y < box.height - 200; y += 7) {
        for (var x = 40.0; x < box.width - 40; x += 7) {
          final hit = controller.hitTest(Offset(x, y), box);
          if (hit?.atom != null && !exclude.contains(hit!.atom)) {
            return Offset(x, y);
          }
        }
      }
      return null;
    }

    for (var i = 0; i < 3; i++) {
      final spot = atomSpot(controller.picks.toSet())!;
      final topLeft = tester.getTopLeft(paintFinder);
      await tester.tapAt(topLeft + spot);
      await tester.pump(const Duration(milliseconds: 300));
      expect(controller.picks.length, i + 1);
    }
    expect(controller.selectedAtom, isNull, reason: 'no atom details');
    final value = tester.widget<Text>(
      find.byKey(const Key('measurement-value')),
    );
    expect(value.data, startsWith('Angle'));
    expect(value.data, endsWith('°'));

    await tester.tap(find.text('Keep'));
    await tester.pump();
    expect(controller.pinned, hasLength(1));
    expect(controller.picks, isEmpty);

    await tester.tap(find.byTooltip('Done measuring').first);
    await tester.pump();
    expect(controller.measuring, isFalse);
    expect(controller.pinned, hasLength(1), reason: 'kept stays drawn');
  });

  testWidgets('composition sheet', (tester) async {
    await pumpViewer(tester);
    await chooseMenuItem(tester, 'Composition');
    expect(find.text('Modelled mass 20.5 kDa'), findsOneWidget);
    expect(find.text('Elements · 1559 atoms'), findsOneWidget);
    final list = find.byType(Scrollable).last;
    await tester.scrollUntilVisible(
      find.text('Chains · 2'),
      200,
      scrollable: list,
    );
    await tester.scrollUntilVisible(find.text('MK1'), 200, scrollable: list);
    expect(find.text('Water'), findsWidgets);
  });

  testWidgets('focusing a ligand shows its interactions', (tester) async {
    await pumpViewer(tester);
    final controller = controllerOf(tester);
    expect(find.textContaining('interactions'), findsNothing);

    await tester.tap(find.text('MK1 B902'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(controller.interactions, isNotEmpty);
    final n = controller.interactions.length;
    expect(find.text('$n interactions'), findsOneWidget);

    await tester.tap(find.textContaining('H-bond'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('MK1 B902 · interactions'), findsOneWidget);
    expect(find.textContaining('B/ASP25'), findsWidgets);
    await tester.tapAt(const Offset(10, 10)); // close the sheet
    await tester.pump(const Duration(milliseconds: 500));

    await tester.tap(find.text('$n interactions'));
    await tester.pump();
    expect(controller.showInteractions, isFalse);

    await tester.tap(find.text('MK1 B902'));
    await tester.pump(const Duration(seconds: 1));
    expect(controller.interactions, isEmpty);
  });
}
