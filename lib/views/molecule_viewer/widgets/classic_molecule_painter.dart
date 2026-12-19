import 'package:swifty_protein/core/constants/app_theme.dart';

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../models/atom.dart';
import '../../../models/bond.dart';
import '../../../render/camera.dart';
import '../../../render/projection.dart';

/// The original renderer: one gradient shader and one draw call per atom
/// and per half bond, sorted on the CPU. Kept for the performance
/// comparison in the viewer's stats overlay.
class ClassicMoleculePainter extends CustomPainter {
  final List<Atom> atoms;
  final List<Bond> bonds;
  final OrbitCamera camera;
  final Atom? selectedAtom;

  // Cached projected atoms for hit testing
  final List<ProjectedAtomItem> _cachedProjectedAtoms = [];

  ClassicMoleculePainter({
    required this.atoms,
    required this.bonds,
    required this.camera,
    this.selectedAtom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (atoms.isEmpty) return;

    _cachedProjectedAtoms.clear();

    final atomProjectedMap =
        <Atom, (Offset screenPos, double depth, double scale)>{};

    // 1. Project all atoms to 2D screen coordinates
    for (final atom in atoms) {
      final proj = MolecularProjector.projectPoint(atom.position, camera, size);
      atomProjectedMap[atom] = proj;

      // Ball-and-Stick: sphere radius proportional to Van der Waals radius
      final baseRadius = atom.vdwRadius * 0.38;
      final screenRadius = math.max(4.0, baseRadius * proj.$3);
      final isSelected = identical(selectedAtom, atom);

      _cachedProjectedAtoms.add(
        ProjectedAtomItem(
          atom: atom,
          screenPos: proj.$1,
          depth: proj.$2,
          screenRadius: screenRadius,
          isSelected: isSelected,
        ),
      );
    }

    // 2. Prepare items list for depth sorting
    final renderItems = <RenderItem>[];
    renderItems.addAll(_cachedProjectedAtoms);

    // 3. Project bonds (sticks)
    for (final bond in bonds) {
      final proj1 = atomProjectedMap[bond.atom1];
      final proj2 = atomProjectedMap[bond.atom2];
      if (proj1 == null || proj2 == null) continue;

      final midPos = (proj1.$1 + proj2.$1) / 2;
      final midDepth = (proj1.$2 + proj2.$2) / 2;
      final avgScale = (proj1.$3 + proj2.$3) / 2;

      // Bond cylinder thinner than atom spheres
      final thickness = math.max(2.5, 0.18 * avgScale);

      // Half bond towards atom 1
      renderItems.add(
        ProjectedBondSegmentItem(
          bond: bond,
          start: proj1.$1,
          end: midPos,
          color: bond.atom1.cpkColor,
          depth: (proj1.$2 + midDepth) / 2,
          thickness: thickness,
        ),
      );

      // Half bond towards atom 2
      renderItems.add(
        ProjectedBondSegmentItem(
          bond: bond,
          start: midPos,
          end: proj2.$1,
          color: bond.atom2.cpkColor,
          depth: (midDepth + proj2.$2) / 2,
          thickness: thickness,
        ),
      );
    }

    // 4. Painter's algorithm: sort by depth descending (furthest rendered first)
    renderItems.sort((a, b) => b.depth.compareTo(a.depth));

    // 5. Draw sorted items
    final bondPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    for (final item in renderItems) {
      if (item is ProjectedBondSegmentItem) {
        _drawBondSegment(canvas, item, bondPaint);
      } else if (item is ProjectedAtomItem) {
        _drawAtomSphere(canvas, item);
      }
    }
  }

  void _drawBondSegment(
    Canvas canvas,
    ProjectedBondSegmentItem item,
    Paint paint,
  ) {
    paint.color = item.color.withValues(alpha: 0.95);
    paint.strokeWidth = item.thickness;
    canvas.drawLine(item.start, item.end, paint);
  }

  void _drawAtomSphere(Canvas canvas, ProjectedAtomItem item) {
    final center = item.screenPos;
    final r = item.screenRadius;

    // Selection ring if atom is tapped
    if (item.isSelected) {
      final glowPaint = Paint()
        ..color = AppTheme.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.0;
      canvas.drawCircle(center, r + 4.0, glowPaint);
    }

    // 3D Phong shading illusion via RadialGradient offset towards upper-left light source
    final lightOffset = Offset(-r * 0.35, -r * 0.35);

    final baseColor = item.atom.cpkColor;
    final isWhite = baseColor == const Color(0xFFFFFFFF);

    final highlightColor = isWhite
        ? Colors.white
        : Color.lerp(baseColor, Colors.white, 0.75)!;
    final diffuseColor = baseColor;
    final shadowColor = isWhite
        ? const Color(0xFF9E9E9E)
        : Color.lerp(baseColor, Colors.black, 0.65)!;

    final gradient = RadialGradient(
      center: Alignment(lightOffset.dx / r, lightOffset.dy / r),
      radius: 0.9,
      colors: [highlightColor, diffuseColor, shadowColor],
      stops: const [0.0, 0.35, 1.0],
    );

    final spherePaint = Paint()
      ..shader = gradient.createShader(
        Rect.fromCircle(center: center, radius: r),
      )
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, r, spherePaint);

    // Subtle edge contour for depth
    final outlinePaint = Paint()
      ..color = shadowColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    canvas.drawCircle(center, r, outlinePaint);
  }

  /// Hit testing: returns the closest atom under [tapPos], or null if none tapped
  Atom? hitTestAtom(Offset tapPos) {
    Atom? closestAtom;
    double minDepth = double.infinity;

    for (final item in _cachedProjectedAtoms) {
      final dist = (tapPos - item.screenPos).distance;
      if (dist <= item.screenRadius + 8.0) {
        if (item.depth < minDepth) {
          minDepth = item.depth;
          closestAtom = item.atom;
        }
      }
    }
    return closestAtom;
  }

  @override
  bool shouldRepaint(covariant ClassicMoleculePainter oldDelegate) {
    return true;
  }
}
