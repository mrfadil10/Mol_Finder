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
}
