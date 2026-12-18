import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/render/camera.dart';
import 'package:swifty_protein/render/projection.dart';
import 'package:vector_math/vector_math_64.dart';

void main() {
  const viewport = Size(400, 400);

  OrbitCamera straightOn() =>
      OrbitCamera(distance: 20, orientation: Quaternion.identity());

  Offset project(OrbitCamera camera, Vector3 p) =>
      MolecularProjector.projectPoint(p, camera, viewport).$1;

  test('the target projects to the center of the viewport', () {
    final camera = OrbitCamera(target: Vector3(3, -2, 7));
    expect(project(camera, Vector3(3, -2, 7)), const Offset(200, 200));
  });

  test('the view is not mirrored', () {
    // Molecule x maps to screen right, molecule y to screen down, and z away
    // from the viewer: a right-handed frame, so chirality is preserved.
    final camera = straightOn();
    expect(project(camera, Vector3(1, 0, 0)).dx, greaterThan(200));
    expect(project(camera, Vector3(0, 1, 0)).dy, greaterThan(200));
    final near = MolecularProjector.projectPoint(
      Vector3(0, 0, -1),
      camera,
      viewport,
    );
    final far = MolecularProjector.projectPoint(
      Vector3(0, 0, 1),
      camera,
      viewport,
    );
    expect(near.$2, lessThan(far.$2));
  });

  test('the side facing the viewer follows the finger', () {
    final front = Vector3(0, 0, -5);

    final right = straightOn()..rotate(const Offset(50, 0));
    expect(project(right, front).dx, greaterThan(200));

    final down = straightOn()..rotate(const Offset(0, 50));
    expect(project(down, front).dy, greaterThan(200));
  });

  test(
    'vertical drags rotate about the screen axis whatever the orientation',
    () {
      // Turn the molecule sideways first; the old yaw/pitch camera would then
      // tilt the molecule around the wrong axis on a vertical drag.
      final camera = straightOn()..rotate(const Offset(157, 0)); // ~90°
      final before = camera.toView(Vector3(0, 0, -5));
      camera.rotate(const Offset(0, 40));
      final after = camera.toView(Vector3(0, 0, -5));
      // A pure vertical drag never moves points sideways on screen.
      expect(after.x, closeTo(before.x, 1e-9));
    },
  );

  test('rotation preserves distances', () {
    final camera = OrbitCamera()
      ..rotate(const Offset(30, -70))
      ..rotate(const Offset(-120, 15));
    final a = camera.toView(Vector3(1, 2, 3));
    final b = camera.toView(Vector3(-2, 0.5, 4));
    expect(
      a.distanceTo(b),
      closeTo(Vector3(1, 2, 3).distanceTo(Vector3(-2, 0.5, 4)), 1e-9),
    );
  });

  test('zoom is clamped and reset restores the default view', () {
    final camera = OrbitCamera()..zoom(1000);
    expect(camera.distance, OrbitCamera.minDistance);
    camera
      ..rotate(const Offset(80, 80))
      ..addPan(const Offset(10, 10))
      ..reset(Vector3(1, 1, 1), 4);
    expect(camera.pan, Offset.zero);
    expect(camera.target, Vector3(1, 1, 1));
    expect(camera.distance, 15.0);
  });
}
