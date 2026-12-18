import 'dart:io';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/cif_parser.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/residue.dart';
import 'package:swifty_protein/render/camera.dart';
import 'package:swifty_protein/render/scene_composer.dart';
import 'package:swifty_protein/render/scene_renderer.dart';
import 'package:swifty_protein/render/sprite_atlas.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  final hsg = StructureParser.parse(
    File('test/fixtures/1HSG.cif').readAsStringSync(),
  );

  group('scene composition', () {
    test('cartoon: ribbons for chains, sticks for the ligand only', () {
      final scene = SceneComposer.compose(hsg, const ViewOptions());
      expect(scene.triangleCount, greaterThan(5000));
      final residues = scene.sphereAtoms.map((a) => a.residue!.kind).toSet();
      expect(residues, {ResidueKind.ligand});
      // One pick point per residue with a Cα.
      expect(scene.traceResidues, hasLength(198));
    });

    test('mesh triangles face outward', () {
      final scene = SceneComposer.compose(hsg, const ViewOptions());
      for (var t = 0; t < scene.triangleCount; t++) {
        final face = Vector3(
          scene.faceNormals[3 * t],
          scene.faceNormals[3 * t + 1],
          scene.faceNormals[3 * t + 2],
        );
        expect(face.length, closeTo(1, 1e-3));
        final average = Vector3.zero();
        for (var j = 0; j < 3; j++) {
          final v = scene.meshTriangles[3 * t + j];
          average.add(
            Vector3(
              scene.meshNormals[3 * v],
              scene.meshNormals[3 * v + 1],
              scene.meshNormals[3 * v + 2],
            ),
          );
        }
        // The winding agrees with the surface normal, which back-face
        // culling relies on.
        expect(face.dot(average), greaterThan(0));
      }
    });

    test('focusing a ligand adds its pocket as sticks', () {
      final ligand = hsg.ligands.single;
      final plain = SceneComposer.compose(hsg, const ViewOptions());
      final focused = SceneComposer.compose(
        hsg,
        ViewOptions(focusLigand: ligand),
      );
      final pocket = focused.sphereAtoms
          .map((a) => a.residue!)
          .where((r) => r.isPolymer)
          .toSet();
      expect(pocket.length, greaterThan(10));
      // The catalytic aspartates of both chains line the pocket.
      expect(
        pocket.where((r) => r.name == 'ASP' && r.number == '25'),
        hasLength(2),
      );
      expect(focused.sphereCount, greaterThan(plain.sphereCount));
    });

    test('water is hidden unless asked for', () {
      bool hasWater(ViewOptions o) => SceneComposer.compose(
        hsg,
        o,
      ).sphereAtoms.any((a) => a.residue?.kind == ResidueKind.water);
      const bas = ViewOptions(representation: Representation.ballAndStick);
      expect(hasWater(bas), isFalse);
      expect(
        hasWater(
          const ViewOptions(
            representation: Representation.ballAndStick,
            showWater: true,
          ),
        ),
        isTrue,
      );
    });

    test('ligands from the dictionary offer no cartoon', () {
      final atp = CifParser.parse(
        File('test/fixtures/ATP.cif').readAsStringSync(),
      );
      expect(
        ViewOptions.representationsFor(atp),
        isNot(contains(Representation.cartoon)),
      );
      final scene = SceneComposer.compose(atp, ViewOptions.defaultsFor(atp));
      expect(scene.sphereCount, atp.atoms.length);
      expect(scene.cylinderCount, 2 * atp.bonds.length);
    });
  });

  group('renderer', () {
    late SpriteAtlas atlas;
    final scene = SceneComposer.compose(
      hsg,
      const ViewOptions(representation: Representation.ballAndStick),
    );
    final camera = OrbitCamera()..reset(hsg.centerOfMass, hsg.boundingRadius);
    const size = Size(600, 600);

    setUpAll(() async => atlas = await SpriteAtlas.build(scene.palette));

    test('draws a whole frame in one call', () {
      final stats = SceneRenderer(scene)
          .paint(Canvas(PictureRecorder()), size, camera, atlas);
      expect(stats.drawCalls, 1);
      expect(stats.spheres, scene.sphereCount);
    });

    test('back faces of the cartoon are culled', () {
      final cartoon = SceneComposer.compose(hsg, const ViewOptions());
      final stats = SceneRenderer(cartoon)
          .paint(Canvas(PictureRecorder()), size, camera, atlas);
      // A closed tube shows roughly half its triangles.
      expect(stats.triangles, lessThan(cartoon.triangleCount * 0.7));
      expect(stats.triangles, greaterThan(cartoon.triangleCount * 0.3));
    });

    test('tapping an atom picks the front-most one there', () {
      final renderer = SceneRenderer(scene);
      final atom = hsg.ligands.single.atoms.first;
      final screen = _project(atom.position, camera, size);
      final pick = renderer.hitTest(screen, size, camera);
      expect(pick?.atom, isNotNull);
      // Whatever was picked is at that spot and not behind the ligand atom.
      final picked = _project(pick!.atom!.position, camera, size);
      expect((picked - screen).distance, lessThan(30));
    });

    test('tapping empty space picks nothing', () {
      expect(
        SceneRenderer(scene).hitTest(const Offset(2, 2), size, camera),
        isNull,
      );
    });
  });
}

Offset _project(Vector3 p, OrbitCamera camera, Size size) {
  final v = camera.toView(p);
  final focal = size.shortestSide * 0.9;
  final scale = focal / (v.z + camera.distance);
  return Offset(
    size.width / 2 + v.x * scale + camera.pan.dx,
    size.height / 2 + v.y * scale + camera.pan.dy,
  );
}
