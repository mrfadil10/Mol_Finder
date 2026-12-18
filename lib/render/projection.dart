import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

import '../models/atom.dart';
import '../models/bond.dart';
import 'camera.dart';

abstract class RenderItem {
  double get depth;
}

class ProjectedAtomItem extends RenderItem {
  final Atom atom;
  final Offset screenPos;
  @override
  final double depth;
  final double screenRadius;
  final bool isSelected;

  ProjectedAtomItem({
    required this.atom,
    required this.screenPos,
    required this.depth,
    required this.screenRadius,
    this.isSelected = false,
  });
}

class ProjectedBondSegmentItem extends RenderItem {
  final Bond bond;
  final Offset start;
  final Offset end;
  final Color color;
  @override
  final double depth;
  final double thickness;

  ProjectedBondSegmentItem({
    required this.bond,
    required this.start,
    required this.end,
    required this.color,
    required this.depth,
    required this.thickness,
  });
}

class MolecularProjector {
  /// Projects 3D atom position to screen coordinates
  static (Offset screenPos, double depth, double scale) projectPoint(
    Vector3 point,
    OrbitCamera camera,
    Size viewportSize,
  ) {
    final view = camera.toView(point);

    final depth = math.max(0.1, view.z + camera.distance);
    final focalLength = math.min(viewportSize.width, viewportSize.height) * 0.9;
    final scale = focalLength / depth;

    final screenX = viewportSize.width / 2 + view.x * scale + camera.pan.dx;
    final screenY = viewportSize.height / 2 + view.y * scale + camera.pan.dy;

    return (Offset(screenX, screenY), depth, scale);
  }
}
