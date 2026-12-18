import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

/// Camera for the molecule view.
///
/// View space has x to the right, y down and z into the screen, matching
/// screen coordinates (a right-handed frame, so molecules are never mirrored).
/// [orientation] rotates the molecule into view space. Drags rotate around
/// the screen's own axes (a trackball), so dragging feels the same however
/// the molecule is already turned.
class OrbitCamera {
  static const double radiansPerPixel = 0.01;
  static const double minDistance = 5.0;
  static const double maxDistance = 500.0;

  Vector3 target;
  double distance;
  Quaternion orientation;
  Offset pan;

  OrbitCamera({
    Vector3? target,
    this.distance = 40.0,
    Quaternion? orientation,
    this.pan = Offset.zero,
  }) : target = target ?? Vector3.zero(),
       orientation = orientation ?? defaultOrientation();

  /// A slight three-quarter view, so flat molecules don't start edge-on.
  static Quaternion defaultOrientation() =>
      Quaternion.axisAngle(Vector3(1, 0, 0), -0.3) *
      Quaternion.axisAngle(Vector3(0, 1, 0), -0.5);

  /// Rotates the molecule so the side facing the viewer follows a drag of
  /// [delta] screen pixels.
  void rotate(Offset delta) {
    final angle = delta.distance * radiansPerPixel;
    if (angle == 0) return;
    // Axis perpendicular to the drag, in the screen plane.
    final axis = Vector3(delta.dy, -delta.dx, 0)..normalize();
    // vector_math composes `a * b` as "rotate by a, then by b", so the drag
    // goes last to act in view space.
    orientation = (orientation * Quaternion.axisAngle(axis, -angle))
      ..normalize();
  }

  /// Molecule-space [point] in view space (before perspective).
  Vector3 toView(Vector3 point) => orientation.rotated(point - target);

  void zoom(double factor) {
    distance = (distance / factor).clamp(minDistance, maxDistance);
  }

  void addPan(Offset delta) {
    pan += delta;
  }

  void reset(Vector3 newTarget, double boundingRadius) {
    target = newTarget;
    distance = math
        .max(15.0, boundingRadius * 2.3)
        .clamp(minDistance, maxDistance);
    orientation = defaultOrientation();
    pan = Offset.zero;
  }
}
