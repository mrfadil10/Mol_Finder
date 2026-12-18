import 'dart:math' as math;
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import '../models/residue.dart';
import 'scene.dart';

/// Builds cartoon (ribbon) meshes for polymer chains.
///
/// The backbone is a Catmull-Rom spline through each residue's guide atom
/// (Cα for proteins, P for nucleic acids). The ribbon's width follows the
/// carbonyl C=O direction, which lies in the plane of a β-sheet and along
/// the axis of a helix, so sheets come out flat and helices face outward.
/// The cross-section is an ellipse whose size depends on the secondary
/// structure: wide and thin for helices and strands (strands end in an
/// arrowhead), a round tube for coils.
class CartoonBuilder {
  final SceneBuilder out;

  /// Spline samples per residue, and vertices around each cross-section.
  final int samplesPerResidue;
  final int sides;

  CartoonBuilder(this.out, {this.samplesPerResidue = 6, this.sides = 10});

  static const double coilRadius = 0.28;
  static const double helixHalfWidth = 1.25;
  static const double sheetHalfWidth = 1.1;
  static const double arrowHalfWidth = 1.75;
  static const double ribbonHalfThickness = 0.28;

  /// Residues further apart than this are not connected (missing residues).
  static const double maxProteinGap = 4.3;
  static const double maxNucleicGap = 8.0;

  void addChain(Chain chain, Color Function(Residue) colorOf) {
    final nucleic = chain.kind == ResidueKind.nucleic;
    final maxGap = nucleic ? maxNucleicGap : maxProteinGap;

    var segment = <_Guide>[];
    void flush() {
      if (segment.length >= 2) _addSegment(segment, colorOf, nucleic);
      segment = [];
    }

    for (final residue in chain.residues) {
      final guide = _Guide.of(residue, nucleic: nucleic);
      if (guide == null) {
        flush();
        continue;
      }
      if (segment.isNotEmpty &&
          segment.last.position.distanceTo(guide.position) > maxGap) {
        flush();
      }
      segment.add(guide);
      out.addTracePoint(guide.position, residue);
    }
    flush();
  }

  void _addSegment(
    List<_Guide> guides,
    Color Function(Residue) colorOf,
    bool nucleic,
  ) {
    final n = guides.length;
    final points = [for (final g in guides) g.position];

    // Width directions: carbonyl vectors, flipped where needed so that
    // consecutive ones agree (strands alternate, which would twist the
    // ribbon), then made perpendicular to the backbone below.
    final widths = <Vector3>[];
    for (var i = 0; i < n; i++) {
      var w = guides[i].side ?? _fallbackSide(points, i);
      if (i > 0 && w.dot(widths[i - 1]) < 0) w = -w;
      widths.add(w);
    }

    Vector3 point(int i) {
      if (i < 0) return points[0] * 2.0 - points[1];
      if (i >= n) return points[n - 1] * 2.0 - points[n - 2];
      return points[i];
    }

    final ringStarts = <int>[];
    Vector3? previousSide;
    final total = (n - 1) * samplesPerResidue;

    for (var s = 0; s <= total; s++) {
      final u = s / samplesPerResidue; // position along the chain
      final i = math.min(u.floor(), n - 2);
      final t = u - i;

      final p0 = point(i - 1), p1 = point(i), p2 = point(i + 1);
      final p3 = point(i + 2);
      final position = _catmullRom(p0, p1, p2, p3, t);
      final tangent = _catmullRomTangent(p0, p1, p2, p3, t)..normalize();

      var side = widths[i] * (1 - t) + widths[i + 1] * t;
      side = side - tangent * side.dot(tangent);
      if (side.length2 < 1e-8) {
        side = previousSide ?? _anyPerpendicular(tangent);
      }
      side.normalize();
      if (previousSide != null && side.dot(previousSide) < 0) side = -side;
      previousSide = side;
      final up = tangent.cross(side)..normalize();

      final nearest = math.min(u.round(), n - 1);
      final residue = guides[nearest].residue;
      final (halfWidth, halfThickness) = nucleic
          ? (coilRadius * 1.6, coilRadius * 1.6)
          : _crossSection(guides, nearest, u);
      final color = colorOf(residue);

      ringStarts.add(
        _addRing(position, side, up, halfWidth, halfThickness, color),
      );
    }

    for (var r = 0; r + 1 < ringStarts.length; r++) {
      final a = ringStarts[r], b = ringStarts[r + 1];
      for (var k = 0; k < sides; k++) {
        final k1 = (k + 1) % sides;
        out.addTriangle(a + k, b + k, b + k1);
        out.addTriangle(a + k, b + k1, a + k1);
      }
    }

    _addCap(
      ringStarts.first,
      -_segmentDirection(points, 0),
      colorOf(guides.first.residue),
    );
    _addCap(
      ringStarts.last,
      _segmentDirection(points, n - 1),
      colorOf(guides.last.residue),
    );
  }

  /// Half-width and half-thickness at chain position [u].
  (double, double) _crossSection(List<_Guide> guides, int nearest, double u) {
    final ss = guides[nearest].residue.secondaryStructure;
    switch (ss) {
      case SecondaryStructure.helix:
        return (helixHalfWidth, ribbonHalfThickness);
      case SecondaryStructure.sheet:
        final isLast =
            nearest == guides.length - 1 ||
            guides[nearest + 1].residue.secondaryStructure !=
                SecondaryStructure.sheet;
        if (!isLast) return (sheetHalfWidth, ribbonHalfThickness);
        // Arrowhead over the strand's last residue.
        final f = ((u - (nearest - 0.5)).clamp(0.0, 1.0));
        return (
          arrowHalfWidth + (coilRadius - arrowHalfWidth) * f,
          ribbonHalfThickness,
        );
      case SecondaryStructure.coil:
        return (coilRadius, coilRadius);
    }
  }

  int _addRing(
    Vector3 center,
    Vector3 side,
    Vector3 up,
    double halfWidth,
    double halfThickness,
    Color color,
  ) {
    int first = -1;
    for (var k = 0; k < sides; k++) {
      final angle = 2 * math.pi * k / sides;
      final c = math.cos(angle), s = math.sin(angle);
      final position =
          center + side * (c * halfWidth) + up * (s * halfThickness);
      final normal = (side * (c / halfWidth) + up * (s / halfThickness))
        ..normalize();
      final index = out.addVertex(position, normal, color);
      if (k == 0) first = index;
    }
    return first;
  }

  /// Closes an open end of the tube with a fan around its center.
  void _addCap(int ringStart, Vector3 outward, Color color) {
    // The ring is symmetric, so its center is midway between opposite
    // vertices.
    final center =
        (out.vertexPosition(ringStart) +
            out.vertexPosition(ringStart + sides ~/ 2)) *
        0.5;
    final hub = out.addVertex(center, outward, color);
    for (var k = 0; k < sides; k++) {
      out.addTriangle(hub, ringStart + k, ringStart + (k + 1) % sides);
    }
  }

  static Vector3 _segmentDirection(List<Vector3> points, int i) {
    final d = i == 0 ? points[1] - points[0] : points[i] - points[i - 1];
    return d.normalized();
  }

  /// When a residue lacks its C or O atom: the direction from the chain's
  /// local curvature.
  static Vector3 _fallbackSide(List<Vector3> points, int i) {
    if (i == 0 || i == points.length - 1) {
      final d = i == 0 ? points[1] - points[0] : points[i] - points[i - 1];
      return _anyPerpendicular(d.normalized());
    }
    final curvature = points[i - 1] + points[i + 1] - points[i] * 2.0;
    return curvature.length2 < 1e-8
        ? _anyPerpendicular((points[i + 1] - points[i - 1]).normalized())
        : curvature.normalized();
  }

  static Vector3 _anyPerpendicular(Vector3 v) {
    final helper = v.x.abs() < 0.9 ? Vector3(1, 0, 0) : Vector3(0, 1, 0);
    return v.cross(helper)..normalize();
  }

  static Vector3 _catmullRom(
    Vector3 p0,
    Vector3 p1,
    Vector3 p2,
    Vector3 p3,
    double t,
  ) {
    final t2 = t * t, t3 = t2 * t;
    return (p1 * 2.0 +
            (p2 - p0) * t +
            (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * t2 +
            (p1 * 3.0 - p0 - p2 * 3.0 + p3) * t3) *
        0.5;
  }

  static Vector3 _catmullRomTangent(
    Vector3 p0,
    Vector3 p1,
    Vector3 p2,
    Vector3 p3,
    double t,
  ) {
    final t2 = t * t;
    final d =
        ((p2 - p0) +
            (p0 * 2.0 - p1 * 5.0 + p2 * 4.0 - p3) * (2 * t) +
            (p1 * 3.0 - p0 - p2 * 3.0 + p3) * (3 * t2)) *
        0.5;
    return d.length2 < 1e-10 ? (p2 - p1) : d;
  }
}

/// A residue's backbone point and, if known, its ribbon width direction.
class _Guide {
  final Residue residue;
  final Vector3 position;
  final Vector3? side;

  _Guide(this.residue, this.position, this.side);

  static _Guide? of(Residue residue, {required bool nucleic}) {
    if (nucleic) {
      final p = residue.atom('P') ?? residue.atom("C4'");
      if (p == null) return null;
      return _Guide(residue, p.position.clone(), null);
    }
    final ca = residue.atom('CA');
    if (ca == null) return null;
    final c = residue.atom('C');
    final o = residue.atom('O');
    final side = (c != null && o != null)
        ? (o.position - c.position).normalized()
        : null;
    return _Guide(residue, ca.position.clone(), side);
  }
}
