import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/constants/app_theme.dart';
import '../../../models/atom.dart';
import '../../../models/bond.dart';
import '../../../models/molecule.dart';
import '../render/camera.dart';
import '../render/projection.dart';

class MoleculePainter extends CustomPainter {
  final Molecule molecule;
  final OrbitCamera camera;
  final Atom? selectedAtom;
  final Bond? selectedBond;
  final (Atom, Atom)? measuredAtoms;
  final VisualizationMode mode;
  final bool showLabels;
  final bool highlightSameElement;

  // Cached projected atoms & bonds for fast hit testing
  final List<ProjectedAtomItem> _cachedProjectedAtoms = [];
  final List<ProjectedBondSegmentItem> _cachedProjectedBonds = [];

  MoleculePainter({
    required this.molecule,
    required this.camera,
    this.selectedAtom,
    this.selectedBond,
    this.measuredAtoms,
    this.mode = VisualizationMode.ballAndStick,
    this.showLabels = false,
    this.highlightSameElement = true,
  });

  @override
  void paint(Canvas canvas, Size size) {
    if (molecule.atoms.isEmpty) return;

    _cachedProjectedAtoms.clear();
    _cachedProjectedBonds.clear();

    final atomProjectedMap = <Atom, (Offset screenPos, double depth, double scale)>{};

    // 1. Project all atoms to 2D screen coordinates
    for (final atom in molecule.atoms) {
      final proj = MolecularProjector.projectPoint(atom.position, camera, size);
      atomProjectedMap[atom] = proj;

      double baseRadius;
      switch (mode) {
        case VisualizationMode.spaceFilling:
          baseRadius = atom.vdwRadius;
          break;
        case VisualizationMode.stick:
          baseRadius = 0.22;
          break;
        case VisualizationMode.wireframe:
          baseRadius = 0.1;
          break;
        case VisualizationMode.ballAndStick:
          baseRadius = atom.vdwRadius * 0.38;
          break;
      }

      final screenRadius = math.max(3.0, baseRadius * proj.$3);
      final isSelected = selectedAtom?.id == atom.id;
      final isHighlighted = highlightSameElement &&
          selectedAtom != null &&
          selectedAtom!.symbol == atom.symbol &&
          !isSelected;

      _cachedProjectedAtoms.add(ProjectedAtomItem(
        atom: atom,
        screenPos: proj.$1,
        depth: proj.$2,
        screenRadius: screenRadius,
        isSelected: isSelected,
        isHighlighted: isHighlighted,
      ));
    }

    // 2. Prepare items list for depth sorting
    final renderItems = <RenderItem>[];

    // Add atom items (unless wireframe mode)
    if (mode != VisualizationMode.wireframe) {
      renderItems.addAll(_cachedProjectedAtoms);
    }

    // Add bonds (unless space-filling mode, where bonds are obscured inside spheres)
    if (mode != VisualizationMode.spaceFilling) {
      for (final bond in molecule.bonds) {
        final proj1 = atomProjectedMap[bond.atom1];
        final proj2 = atomProjectedMap[bond.atom2];
        if (proj1 == null || proj2 == null) continue;

        final midPos = (proj1.$1 + proj2.$1) / 2;
        final midDepth = (proj1.$2 + proj2.$2) / 2;
        final avgScale = (proj1.$3 + proj2.$3) / 2;

        double thickness;
        switch (mode) {
          case VisualizationMode.stick:
            thickness = math.max(3.0, 0.32 * avgScale);
            break;
          case VisualizationMode.wireframe:
            thickness = 2.0;
            break;
          case VisualizationMode.ballAndStick:
          default:
            thickness = math.max(2.5, 0.18 * avgScale);
            break;
        }

        // Half bond towards atom 1
        final seg1 = ProjectedBondSegmentItem(
          bond: bond,
          start: proj1.$1,
          end: midPos,
          color: bond.atom1.cpkColor,
          depth: (proj1.$2 + midDepth) / 2,
          thickness: thickness,
        );
        renderItems.add(seg1);
        _cachedProjectedBonds.add(seg1);

        // Half bond towards atom 2
        final seg2 = ProjectedBondSegmentItem(
          bond: bond,
          start: midPos,
          end: proj2.$1,
          color: bond.atom2.cpkColor,
          depth: (midDepth + proj2.$2) / 2,
          thickness: thickness,
        );
        renderItems.add(seg2);
        _cachedProjectedBonds.add(seg2);
      }
    }

    // 3. Painter's algorithm: sort by depth descending (furthest rendered first)
    renderItems.sort((a, b) => b.depth.compareTo(a.depth));

    // 4. Draw sorted items
    final bondPaint = Paint()
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    final textPainter = TextPainter(textDirection: TextDirection.ltr);

    for (final item in renderItems) {
      if (item is ProjectedBondSegmentItem) {
        _drawBondSegment(canvas, item, bondPaint);
      } else if (item is ProjectedAtomItem) {
        _drawAtomSphere(canvas, item);

        // Draw element label if enabled or selected (Bonus VII.3)
        if (showLabels || item.isSelected) {
          _drawAtomLabel(canvas, item, textPainter);
        }
      }
    }

    // 5. Draw distance measurement overlay if active (Bonus VII.3)
    if (measuredAtoms != null) {
      final p1 = atomProjectedMap[measuredAtoms!.$1];
      final p2 = atomProjectedMap[measuredAtoms!.$2];
      if (p1 != null && p2 != null) {
        _drawMeasurement(canvas, p1.$1, p2.$1, measuredAtoms!.$1, measuredAtoms!.$2, textPainter);
      }
    }
  }

  void _drawBondSegment(
    Canvas canvas,
    ProjectedBondSegmentItem item,
    Paint paint,
  ) {
    final isSelected = selectedBond != null &&
        ((selectedBond!.atom1.id == item.bond.atom1.id &&
                selectedBond!.atom2.id == item.bond.atom2.id) ||
            (selectedBond!.atom1.id == item.bond.atom2.id &&
                selectedBond!.atom2.id == item.bond.atom1.id));

    if (isSelected) {
      final highlightPaint = Paint()
        ..color = AppTheme.atomMint
        ..strokeWidth = item.thickness + 4.0
        ..strokeCap = StrokeCap.round
        ..style = PaintingStyle.stroke;
      canvas.drawLine(item.start, item.end, highlightPaint);
    }

    paint.color = item.color.withValues(alpha: 0.95);
    paint.strokeWidth = item.thickness;

    if (item.bond.order == BondOrder.double && mode != VisualizationMode.wireframe) {
      // Draw double bond as two parallel offset lines
      final delta = item.end - item.start;
      final len = delta.distance;
      if (len > 0) {
        final normal = Offset(-delta.dy / len, delta.dx / len) * (item.thickness * 0.7);
        canvas.drawLine(
          item.start + normal,
          item.end + normal,
          paint..strokeWidth = item.thickness * 0.6,
        );
        canvas.drawLine(
          item.start - normal,
          item.end - normal,
          paint..strokeWidth = item.thickness * 0.6,
        );
      }
    } else {
      canvas.drawLine(item.start, item.end, paint);
    }
  }

  void _drawAtomSphere(Canvas canvas, ProjectedAtomItem item) {
    final center = item.screenPos;
    final r = item.screenRadius;

    // Selection glow (Mint) or same-element highlight glow (Lavender)
    if (item.isSelected) {
      final glowPaint = Paint()
        ..color = AppTheme.atomMint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3.5;
      canvas.drawCircle(center, r + 4.5, glowPaint);
    } else if (item.isHighlighted) {
      final glowPaint = Paint()
        ..color = AppTheme.primaryLavender.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;
      canvas.drawCircle(center, r + 3.0, glowPaint);
    }

    // 3D Phong shading illusion via RadialGradient offset towards upper-left light source
    final lightOffset = Offset(-r * 0.35, -r * 0.35);

    final baseColor = item.atom.cpkColor;
    final isWhite = baseColor == const Color(0xFFFFFFFF);

    final highlightColor = isWhite ? Colors.white : Color.lerp(baseColor, Colors.white, 0.75)!;
    final diffuseColor = baseColor;
    final shadowColor = isWhite
        ? const Color(0xFF9E9E9E)
        : Color.lerp(baseColor, Colors.black, 0.65)!;

    final gradient = RadialGradient(
      center: Alignment(
        lightOffset.dx / r,
        lightOffset.dy / r,
      ),
      radius: 0.9,
      colors: [
        highlightColor,
        diffuseColor,
        shadowColor,
      ],
      stops: const [0.0, 0.35, 1.0],
    );

    final spherePaint = Paint()
      ..shader = gradient.createShader(Rect.fromCircle(center: center, radius: r))
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, r, spherePaint);

    // Subtle edge contour for depth
    final outlinePaint = Paint()
      ..color = shadowColor.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.5;
    canvas.drawCircle(center, r, outlinePaint);
  }

  void _drawAtomLabel(
    Canvas canvas,
    ProjectedAtomItem item,
    TextPainter textPainter,
  ) {
    final text = item.atom.symbol;
    final isDark = item.atom.symbol == 'C' ||
        item.atom.symbol == 'CL' ||
        item.atom.symbol == 'I' ||
        item.atom.symbol == 'BR';

    textPainter.text = TextSpan(
      text: text,
      style: TextStyle(
        color: isDark ? Colors.white : Colors.black87,
        fontSize: math.max(9.0, item.screenRadius * 0.8),
        fontWeight: FontWeight.bold,
        shadows: [
          Shadow(
            color: isDark ? Colors.black : Colors.white,
            blurRadius: 2,
          ),
        ],
      ),
    );

    textPainter.layout();
    final textOffset =
        item.screenPos - Offset(textPainter.width / 2, textPainter.height / 2);
    textPainter.paint(canvas, textOffset);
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

  /// Hit testing: returns the closest bond under [tapPos], or null if none tapped
  Bond? hitTestBond(Offset tapPos) {
    Bond? closestBond;
    double minDistance = 10.0;
    double minDepth = double.infinity;

    for (final item in _cachedProjectedBonds) {
      final dist = _distanceToSegment(tapPos, item.start, item.end);
      if (dist <= minDistance) {
        if (item.depth < minDepth) {
          minDepth = item.depth;
          closestBond = item.bond;
        }
      }
    }
    return closestBond;
  }

  static double _distanceToSegment(Offset p, Offset a, Offset b) {
    final ab = b - a;
    final lengthSq = ab.dx * ab.dx + ab.dy * ab.dy;
    if (lengthSq == 0) return (p - a).distance;
    final t = ((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lengthSq;
    final clampedT = t.clamp(0.0, 1.0);
    final proj = a + ab * clampedT;
    return (p - proj).distance;
  }

  void _drawMeasurement(
    Canvas canvas,
    Offset pos1,
    Offset pos2,
    Atom a1,
    Atom a2,
    TextPainter textPainter,
  ) {
    // 1. Draw connecting cyan dashed line
    final linePaint = Paint()
      ..color = AppTheme.atomMint
      ..strokeWidth = 2.5
      ..style = PaintingStyle.stroke;

    canvas.drawLine(pos1, pos2, linePaint);

    // 2. Small circle nodes on both ends
    final nodePaint = Paint()
      ..color = AppTheme.atomMint
      ..style = PaintingStyle.fill;
    canvas.drawCircle(pos1, 4.0, nodePaint);
    canvas.drawCircle(pos2, 4.0, nodePaint);

    // 3. Distance badge in the center
    final mid = (pos1 + pos2) / 2;
    final distanceAngstrom = a1.position.distanceTo(a2.position);
    final labelText = '${distanceAngstrom.toStringAsFixed(3)} Å';

    textPainter.text = TextSpan(
      text: labelText,
      style: const TextStyle(
        color: AppTheme.bgDark,
        fontSize: 11,
        fontWeight: FontWeight.bold,
      ),
    );
    textPainter.layout();

    final badgeRect = Rect.fromCenter(
      center: mid,
      width: textPainter.width + 12,
      height: textPainter.height + 6,
    );

    final bgPaint = Paint()
      ..color = AppTheme.atomMint
      ..style = PaintingStyle.fill;
    final rrect = RRect.fromRectAndRadius(badgeRect, const Radius.circular(6));
    canvas.drawRRect(rrect, bgPaint);

    textPainter.paint(
      canvas,
      mid - Offset(textPainter.width / 2, textPainter.height / 2),
    );
  }

  @override
  bool shouldRepaint(covariant MoleculePainter oldDelegate) {
    return true;
  }
}
