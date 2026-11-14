import 'dart:math' as math;
import 'package:vector_math/vector_math_64.dart';
import 'atom.dart';
import 'bond.dart';

class Molecule {
  final String id;
  final String name;
  final String formula;
  final double formulaWeight;
  final List<Atom> atoms;
  final List<Bond> bonds;

  late final Vector3 centerOfMass;
  late final double boundingRadius;
  late final Vector3 minBounds;
  late final Vector3 maxBounds;

  Molecule({
    required this.id,
    this.name = '',
    this.formula = '',
    this.formulaWeight = 0.0,
    required this.atoms,
    required this.bonds,
  }) {
    _computeBounds();
  }

  void _computeBounds() {
    if (atoms.isEmpty) {
      centerOfMass = Vector3.zero();
      boundingRadius = 1.0;
      minBounds = Vector3.zero();
      maxBounds = Vector3.zero();
      return;
    }

    double sumX = 0;
    double sumY = 0;
    double sumZ = 0;
    double minX = double.infinity;
    double minY = double.infinity;
    double minZ = double.infinity;
    double maxX = -double.infinity;
    double maxY = -double.infinity;
    double maxZ = -double.infinity;

    for (final atom in atoms) {
      sumX += atom.x;
      sumY += atom.y;
      sumZ += atom.z;

      minX = math.min(minX, atom.x);
      minY = math.min(minY, atom.y);
      minZ = math.min(minZ, atom.z);
      maxX = math.max(maxX, atom.x);
      maxY = math.max(maxY, atom.y);
      maxZ = math.max(maxZ, atom.z);
    }

    final n = atoms.length.toDouble();
    centerOfMass = Vector3(sumX / n, sumY / n, sumZ / n);
    minBounds = Vector3(minX, minY, minZ);
    maxBounds = Vector3(maxX, maxY, maxZ);

    double maxDistSq = 0;
    for (final atom in atoms) {
      final dSq = atom.position.distanceToSquared(centerOfMass);
      if (dSq > maxDistSq) {
        maxDistSq = dSq;
      }
    }
    final computedRadius = math.sqrt(maxDistSq);
    boundingRadius = math.max(1.0, computedRadius);
  }

  Map<String, int> get elementCounts {
    final counts = <String, int>{};
    for (final atom in atoms) {
      counts[atom.symbol] = (counts[atom.symbol] ?? 0) + 1;
    }
    return counts;
  }

  Atom? getAtomById(String id) {
    for (final atom in atoms) {
      if (atom.id == id) return atom;
    }
    return null;
  }
}
