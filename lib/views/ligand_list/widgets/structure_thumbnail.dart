import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/constants/cpk_colors.dart';
import '../../../models/ligand_entry.dart';

/// Draws a [Depiction] as a skeletal formula: carbons are bare vertices,
/// other elements are labelled in their colors, double and triple bonds
/// get extra lines.
class StructureThumbnail extends StatelessWidget {
  final Depiction? depiction;
  final double size;

  const StructureThumbnail({super.key, this.depiction, this.size = 56});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = depiction;
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: theme.colorScheme.surfaceContainerHighest.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: d == null
          ? Icon(
              Icons.science_outlined,
              color: theme.colorScheme.primary,
              size: size * 0.45,
            )
          : CustomPaint(
              painter: SkeletalFormulaPainter(
                d,
                ink: theme.colorScheme.onSurface,
                dark: theme.brightness == Brightness.dark,
              ),
            ),
    );
  }
}

class SkeletalFormulaPainter extends CustomPainter {
  final Depiction depiction;
  final Color ink;
  final bool dark;

  SkeletalFormulaPainter(
    this.depiction, {
    required this.ink,
    required this.dark,
  });

  // Element colors that read on both themes; carbon is plain ink.
  Color _elementColor(String symbol) {
    final c = CpkColors.getColor(symbol.toUpperCase());
    if (symbol == 'C') return ink;
    if (symbol == 'H') return ink.withValues(alpha: 0.7);
    // Darken light CPK colors (S yellow, Cl green) on light backgrounds.
    return dark ? c : Color.lerp(c, const Color(0xFF000000), 0.25)!;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final d = depiction;
    final n = d.atomCount;
    if (n == 0) return;

    // Fit into the box with a margin; single atoms (ions) sit centered.
    var minX = double.infinity, minY = double.infinity;
    var maxX = -double.infinity, maxY = -double.infinity;
    for (var i = 0; i < n; i++) {
      minX = math.min(minX, d.xy[2 * i]);
      maxX = math.max(maxX, d.xy[2 * i]);
      minY = math.min(minY, d.xy[2 * i + 1]);
      maxY = math.max(maxY, d.xy[2 * i + 1]);
    }
    final margin = size.shortestSide * 0.12;
    final span = math.max(math.max(maxX - minX, maxY - minY), 1e-6);
    // Never draw bonds longer than 0.3 of the box: small molecules stay
    // small instead of filling it with huge labels.
    final scale = math.min(
      (size.shortestSide - 2 * margin) / span,
      size.shortestSide * 0.03,
    );
    final cx = (minX + maxX) / 2, cy = (minY + maxY) / 2;
    Offset p(int i) => Offset(
      size.width / 2 + (d.xy[2 * i] - cx) * scale,
      size.height / 2 + (d.xy[2 * i + 1] - cy) * scale,
    );

    final bondLength = 10 * scale;
    final fontSize = (bondLength * 0.62).clamp(5.0, 14.0);
    final labelled = [
      for (var i = 0; i < n; i++) d.elements[i] != 'C' || _isolated(i),
    ];
    final gap = fontSize * 0.55;
    final stroke = (bondLength * 0.09).clamp(0.6, 1.6);

    // Center of each ring-ish neighborhood, to put the inner line of a
    // double bond on the inside.
    final neighbors = List.generate(n, (_) => <int>[]);
    for (var b = 0; b < d.bondCount; b++) {
      final i = d.bonds[3 * b], j = d.bonds[3 * b + 1];
      neighbors[i].add(j);
      neighbors[j].add(i);
    }

    for (var b = 0; b < d.bondCount; b++) {
      final i = d.bonds[3 * b], j = d.bonds[3 * b + 1];
      final order = d.bonds[3 * b + 2];
      var a = p(i), c = p(j);
      final dir = c - a;
      final len = dir.distance;
      if (len < 1e-3) continue;
      final u = dir / len;
      // Stop short of labels.
      if (labelled[i]) a += u * gap;
      if (labelled[j]) c -= u * gap;
      if ((c - a).distance <= 0) continue;

      final paintI = Paint()
        ..color = _elementColor(d.elements[i])
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      final paintJ = Paint()
        ..color = _elementColor(d.elements[j])
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round;
      void line(Offset from, Offset to) {
        final mid = (from + to) / 2;
        canvas.drawLine(from, mid, paintI);
        canvas.drawLine(mid, to, paintJ);
      }

      var normal = Offset(-u.dy, u.dx);
      final offset = bondLength * 0.17;
      if (order == 2) {
        // Put the second line on the side with more neighbors (inside the
        // ring), shortened; terminal double bonds (C=O) stay centered.
        final side = _sideScore(i, j, normal, neighbors, p);
        if (side == 0 ||
            (neighbors[i].length == 1 || neighbors[j].length == 1)) {
          line(a + normal * (offset / 2), c + normal * (offset / 2));
          line(a - normal * (offset / 2), c - normal * (offset / 2));
        } else {
          if (side < 0) normal = -normal;
          line(a, c);
          final trim = u * (bondLength * 0.12);
          line(a + normal * offset + trim, c + normal * offset - trim);
        }
      } else if (order == 3) {
        line(a, c);
        line(a + normal * offset, c + normal * offset);
        line(a - normal * offset, c - normal * offset);
      } else {
        line(a, c);
      }
    }

    for (var i = 0; i < n; i++) {
      if (!labelled[i]) continue;
      final charge = d.charges[i];
      final text =
          d.elements[i] +
          (charge == null
              ? ''
              : charge > 0
              ? (charge == 1 ? '+' : '$charge+')
              : (charge == -1 ? '−' : '${-charge}−'));
      final painter = TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            color: _elementColor(d.elements[i]),
            fontSize: fontSize,
            fontWeight: FontWeight.w700,
            height: 1,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      painter.paint(
        canvas,
        p(i) - Offset(painter.width / 2, painter.height / 2),
      );
      painter.dispose();
    }
  }

  bool _isolated(int i) {
    for (var b = 0; b < depiction.bondCount; b++) {
      if (depiction.bonds[3 * b] == i || depiction.bonds[3 * b + 1] == i) {
        return false;
      }
    }
    return true;
  }

  /// Positive when the neighbors of the bond's atoms lie mostly on the
  /// [normal] side.
  static double _sideScore(
    int i,
    int j,
    Offset normal,
    List<List<int>> neighbors,
    Offset Function(int) p,
  ) {
    final mid = (p(i) + p(j)) / 2;
    var score = 0.0;
    for (final k in [...neighbors[i], ...neighbors[j]]) {
      if (k == i || k == j) continue;
      final v = p(k) - mid;
      score += (v.dx * normal.dx + v.dy * normal.dy).sign;
    }
    return score;
  }

  @override
  bool shouldRepaint(SkeletalFormulaPainter old) =>
      old.depiction != depiction || old.ink != ink || old.dark != dark;
}
