import 'package:swifty_protein/core/constants/app_theme.dart';

import 'dart:math' as math;

import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../models/atom.dart';
import '../models/measurement.dart';
import 'camera.dart';
import 'projection.dart';

/// Draws measurements over the scene: dashed lines between the atoms,
/// numbered markers on the atoms being picked, and the value as a label.
/// Drawn inside the 3D view, so shared screenshots include them.
class MeasurementPainter {
  MeasurementPainter._();

  static const current = AppTheme.green;
  static const kept = AppTheme.yellow;

  static void paint(
    Canvas canvas,
    Size size,
    OrbitCamera camera, {
    required List<Atom> picks,
    required List<Measurement> pinned,
  }) {
    Offset? screen(Vector3 p) {
      final (offset, depth, _) = MolecularProjector.projectPoint(
        p,
        camera,
        size,
      );
      return depth < 0.5 ? null : offset;
    }

    // Label boxes already drawn, so later labels can step around them.
    final placed = <Rect>[];
    for (final m in pinned) {
      _paintMeasurement(canvas, m.atoms, m.valueLabel, kept, screen, placed);
    }
    if (picks.length >= 2) {
      _paintMeasurement(
        canvas,
        picks,
        Measurement(picks).valueLabel,
        current,
        screen,
        placed,
      );
    }
    for (var i = 0; i < picks.length; i++) {
      final p = screen(picks[i].position);
      if (p == null) continue;
      canvas.drawCircle(
        p,
        11,
        Paint()
          ..color = current
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2,
      );
      label(
        canvas,
        p + const Offset(13, -13),
        '${i + 1}',
        current,
        small: true,
      );
    }
  }

  static void _paintMeasurement(
    Canvas canvas,
    List<Atom> atoms,
    String value,
    Color color,
    Offset? Function(Vector3) screen,
    List<Rect> placed,
  ) {
    final points = [for (final a in atoms) screen(a.position)];
    if (points.contains(null)) return;
    final pts = points.cast<Offset>();

    final line = Paint()
      ..color = color
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i + 1 < pts.length; i++) {
      dashed(canvas, pts[i], pts[i + 1], line);
    }

    // Distance: middle of the line. Angle: at the vertex. Torsion: middle
    // of the bond it turns around.
    final anchor = switch (pts.length) {
      2 => (pts[0] + pts[1]) / 2,
      3 => pts[1] + const Offset(0, -18),
      _ => (pts[1] + pts[2]) / 2,
    };
    label(canvas, anchor, value, color, placed: placed);
  }

  static void dashed(Canvas canvas, Offset a, Offset b, Paint paint) {
    const dash = 6.0, gap = 4.0;
    final length = (b - a).distance;
    if (length < 1) return;
    final step = (b - a) / length;
    for (var t = 0.0; t < length; t += dash + gap) {
      canvas.drawLine(
        a + step * t,
        a + step * math.min(t + dash, length),
        paint,
      );
    }
  }

  static void label(
    Canvas canvas,
    Offset center,
    String text,
    Color color, {
    bool small = false,
    List<Rect>? placed,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          color: AppTheme.background,
          fontSize: small ? 11 : 13,
          fontWeight: FontWeight.w700,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final pad = small ? const Offset(5, 2) : const Offset(8, 4);
    var box = Rect.fromCenter(
      center: center,
      width: painter.width + 2 * pad.dx,
      height: painter.height + 2 * pad.dy,
    );
    if (placed != null) {
      // Slide down past any label it would cover; short bonds put several
      // measurements' labels in the same spot.
      for (var tries = 0; tries < 12; tries++) {
        final hit = placed.where((r) => r.overlaps(box.inflate(1)));
        if (hit.isEmpty) break;
        box = box.translate(0, hit.first.bottom + 3 - box.top);
      }
      if ((box.center - center).distance > 1) {
        canvas.drawLine(
          center,
          box.center,
          Paint()
            ..color = color.withValues(alpha: 0.7)
            ..strokeWidth = 1,
        );
      }
      placed.add(box);
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(box.height / 2)),
      Paint()..color = color,
    );
    painter.paint(canvas, box.topLeft + pad);
    painter.dispose();
  }
}
