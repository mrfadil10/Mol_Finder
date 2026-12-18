// Compares the batched renderer with the original per-atom painter.
//   BENCH=1 flutter test test/render/benchmark_test.dart
// Runs in the test VM (JIT, software rasterizer), so absolute numbers are
// pessimistic; the ratio between renderers is what matters.
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/render/camera.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/render/scene_renderer.dart';
import 'package:swifty_protein/render/sprite_atlas.dart';
import 'package:swifty_protein/views/molecule_viewer/widgets/classic_molecule_painter.dart';

void main() {
  const size = Size(1080, 1080);
  const frames = 60;

  Future<(double, double)> measure(
    void Function(Canvas, OrbitCamera) paint,
    OrbitCamera camera,
  ) async {
    var record = 0.0, raster = 0.0;
    for (var f = 0; f < frames + 10; f++) {
      camera.rotate(const Offset(7, 3));
      final watch = Stopwatch()..start();
      final recorder = ui.PictureRecorder();
      paint(Canvas(recorder), camera);
      final picture = recorder.endRecording();
      final recorded = watch.elapsedMicroseconds;
      final image = await picture.toImage(
        size.width.toInt(),
        size.height.toInt(),
      );
      final total = watch.elapsedMicroseconds;
      image.dispose();
      picture.dispose();
      if (f >= 10) {
        // The first 10 frames warm up the JIT.
        record += recorded / 1000;
        raster += (total - recorded) / 1000;
      }
    }
    return (record / frames, raster / frames);
  }

  test('4HHB: batched vs classic', () async {
    final molecule = StructureParser.parse(
      File('test/fixtures/4HHB.cif').readAsStringSync(),
    );
    final scene = SceneComposer.compose(
      molecule,
      const ViewOptions(
        representation: Representation.ballAndStick,
        colorMode: ColorMode.element,
      ),
    );
    final atlas = await SpriteAtlas.build(scene.palette);
    final renderer = SceneRenderer(scene);
    final shown = scene.sphereAtoms.toSet();
    final bonds = molecule.bonds
        .where((b) => shown.contains(b.atom1) && shown.contains(b.atom2))
        .toList();

    OrbitCamera camera() =>
        OrbitCamera()..reset(molecule.centerOfMass, molecule.boundingRadius);

    final batched = await measure(
      (canvas, cam) => renderer.paint(canvas, size, cam, atlas),
      camera(),
    );
    final classic = await measure(
      (canvas, cam) => ClassicMoleculePainter(
        atoms: scene.sphereAtoms,
        bonds: bonds,
        camera: cam,
      ).paint(canvas, size),
      camera(),
    );

    final cartoonScene = SceneComposer.compose(molecule, const ViewOptions());
    final cartoonAtlas = await SpriteAtlas.build(cartoonScene.palette);
    final cartoonRenderer = SceneRenderer(cartoonScene);
    final cartoon = await measure(
      (canvas, cam) => cartoonRenderer.paint(canvas, size, cam, cartoonAtlas),
      camera(),
    );

    String row(String name, (double, double) r) =>
        '$name record ${r.$1.toStringAsFixed(1)} ms, '
        'raster ${r.$2.toStringAsFixed(1)} ms, '
        'total ${(r.$1 + r.$2).toStringAsFixed(1)} ms';
    // ignore: avoid_print
    print(
      [
        'BENCH ${scene.sphereCount} atoms, ${bonds.length} bonds, '
            '${cartoonScene.triangleCount} cartoon triangles',
        row('BENCH Classic, ball & stick:', classic),
        row('BENCH Batched, ball & stick:', batched),
        row('BENCH Batched, cartoon:     ', cartoon),
      ].join('\n'),
    );
  }, skip: Platform.environment['BENCH'] == null ? 'set BENCH=1' : false);
}
