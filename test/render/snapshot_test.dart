// Renders featured scenes to PNG for visual inspection:
//   SNAPSHOT_DIR=/some/dir flutter test test/render/snapshot_test.dart
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/render/camera.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/render/scene_renderer.dart';
import 'package:swifty_protein/render/sprite_atlas.dart';

void main() {
  final dir = Platform.environment['SNAPSHOT_DIR'];

  Future<void> snapshot(
    String id,
    ViewOptions Function(Molecule) options,
    String name,
  ) async {
    final molecule = StructureParser.parse(
      File('test/fixtures/$id.cif').readAsStringSync(),
    );
    final scene = SceneComposer.compose(molecule, options(molecule));
    final atlas = await SpriteAtlas.build(scene.palette);
    final camera = OrbitCamera()
      ..reset(molecule.centerOfMass, molecule.boundingRadius);
    final options0 = options(molecule);
    if (options0.focusLigand != null) {
      final (c, r) = SceneComposer.focusFrame(options0.focusLigand!);
      camera
        ..target = c
        ..distance = r * 2.8;
    }
    const size = Size(800, 800);
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = const Color(0xFF0F141C),
    );
    final stats = SceneRenderer(scene).paint(canvas, size, camera, atlas);
    final image = await recorder.endRecording().toImage(800, 800);
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$dir/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    // ignore: avoid_print
    print(
      '$name shader=${atlas.usedShader} drawCalls=${stats.drawCalls} '
      'spheres=${stats.spheres} cyl=${stats.cylinders} tris=${stats.triangles} '
      'cpu=${stats.cpuMilliseconds.toStringAsFixed(1)}ms',
    );
  }

  test('snapshots', () async {
    await snapshot('1HSG', (_) => const ViewOptions(), '1hsg_cartoon');
    await snapshot(
      '1HSG',
      (_) => const ViewOptions(colorMode: ColorMode.secondaryStructure),
      '1hsg_ss',
    );
    await snapshot(
      '4HHB',
      (_) => const ViewOptions(colorMode: ColorMode.rainbow),
      '4hhb_rainbow',
    );
    await snapshot(
      '4HHB',
      (_) => const ViewOptions(
        representation: Representation.ballAndStick,
        colorMode: ColorMode.element,
      ),
      '4hhb_bas',
    );
    await snapshot(
      '1CRN',
      (_) => const ViewOptions(
        representation: Representation.spacefill,
        colorMode: ColorMode.element,
      ),
      '1crn_spacefill',
    );
    await snapshot('1BNA', (_) => const ViewOptions(), '1bna_cartoon');
    await snapshot(
      '1HSG',
      (m) => ViewOptions(
        focusLigand: m.ligands.firstWhere((l) => l.name == 'MK1'),
      ),
      '1hsg_pocket',
    );
  }, skip: dir == null ? 'set SNAPSHOT_DIR to render' : false);
}
