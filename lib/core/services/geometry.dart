import 'dart:math' as math;

import 'package:vector_math/vector_math_64.dart';

/// Distances and angles between atom positions.
class Geometry {
  Geometry._();

  /// Distance in Å.
  static double distance(Vector3 a, Vector3 b) => a.distanceTo(b);

  /// Angle a-b-c at [b], in degrees (0–180).
  static double angle(Vector3 a, Vector3 b, Vector3 c) {
    final u = a - b, v = c - b;
    final cos = u.dot(v) / (u.length * v.length);
    return _degrees(math.acos(cos.clamp(-1.0, 1.0)));
  }

  /// Torsion (dihedral) angle a-b-c-d around the b-c bond, in degrees
  /// (-180 to 180), with the IUPAC sign: positive when, looking along b→c,
  /// the near bond (a) turns clockwise onto the far bond (d). This is the
  /// convention behind protein φ/ψ angles.
  static double torsion(Vector3 a, Vector3 b, Vector3 c, Vector3 d) {
    final b1 = b - a, b2 = c - b, b3 = d - c;
    final n1 = b1.cross(b2), n2 = b2.cross(b3);
    final y = b2.length * b1.dot(n2);
    final x = n1.dot(n2);
    return _degrees(math.atan2(y, x));
  }

  static double _degrees(double radians) => radians * 180 / math.pi;
}
