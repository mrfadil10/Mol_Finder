import 'dart:ui';

import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../models/interaction.dart';
import 'camera.dart';
import 'measurement_painter.dart';
import 'projection.dart';

/// Draws ligand interactions as colored dashed lines, with a dot on ring
/// centers for π-stacking and the distance on the line.
class InteractionPainter {
  InteractionPainter._();

  static const colors = {
    InteractionType.hydrogenBond: Color(0xFF4FC3F7),
    InteractionType.saltBridge: Color(0xFFFF6E9C),
    InteractionType.piStacking: Color(0xFF7CDB6A),
    InteractionType.metal: Color(0xFFB388FF),
  };

  static void paint(
    Canvas canvas,
    Size size,
    OrbitCamera camera,
    List<Interaction> interactions, {
    bool labels = true,
  }) {
    Offset? screen(Vector3 p) {
      final (offset, depth, _) = MolecularProjector.projectPoint(
        p,
        camera,
        size,
      );
      return depth < 0.5 ? null : offset;
    }

    final placed = <Rect>[];
    for (final i in interactions) {
      final a = screen(i.from), b = screen(i.to);
      if (a == null || b == null) continue;
      final color = colors[i.type]!;
      // A dark halo under each dash keeps the line readable over the
      // busy, colorful pocket.
      final halo = Paint()
        ..color = const Color(0xB3000000)
        ..strokeWidth = 6
        ..strokeCap = StrokeCap.round;
      final line = Paint()
        ..color = color
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round;
      MeasurementPainter.dashed(canvas, a, b, halo);
      MeasurementPainter.dashed(canvas, a, b, line);
      if (i.type == InteractionType.piStacking) {
        for (final p in [a, b]) {
          canvas.drawCircle(p, 6, Paint()..color = const Color(0xB3000000));
          canvas.drawCircle(p, 4.5, Paint()..color = color);
        }
      }
      if (labels && (b - a).distance > 40) {
        MeasurementPainter.label(
          canvas,
          (a + b) / 2,
          i.distance.toStringAsFixed(1),
          color,
          small: true,
          placed: placed,
        );
      }
    }
  }
}
