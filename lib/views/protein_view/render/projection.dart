import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';
import '../../../models/atom.dart';
import '../../../models/bond.dart';
import 'camera.dart';

/// Bonus VII.1: Multiple Visualization Models
enum VisualizationMode {
  ballAndStick,
  spaceFilling, // CPK Van der Waals radii
  stick,        // Emphasized bonds, tiny/no spheres
  wireframe,    // Lines only, no spheres
}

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
  final bool isHighlighted;

  ProjectedAtomItem({
    required this.atom,
    required this.screenPos,
    required this.depth,
    required this.screenRadius,
    this.isSelected = false,
    this.isHighlighted = false,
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
    // 1. Center relative to camera target
    final rel = point - camera.target;

    // 2. Rotate Pitch (around X axis)
    final cosP = math.cos(camera.pitch);
    final sinP = math.sin(camera.pitch);
    final y1 = rel.y * cosP - rel.z * sinP;
    final z1 = rel.y * sinP + rel.z * cosP;
    final x1 = rel.x;

    // 3. Rotate Yaw (around Y axis)
    final cosY = math.cos(camera.yaw);
    final sinY = math.sin(camera.yaw);
    final x2 = x1 * cosY + z1 * sinY;
    final z2 = -x1 * sinY + z1 * cosY;
    final y2 = y1;

    // 4. Perspective distance
    final depth = math.max(0.1, z2 + camera.distance);
    final focalLength = math.min(viewportSize.width, viewportSize.height) * 0.9;
    final scale = focalLength / depth;

    final screenX = viewportSize.width / 2 + x2 * scale + camera.pan.dx;
    final screenY = viewportSize.height / 2 + y2 * scale + camera.pan.dy;

    return (Offset(screenX, screenY), depth, scale);
  }
}
