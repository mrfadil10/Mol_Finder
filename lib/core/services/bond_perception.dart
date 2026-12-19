import 'dart:math' as math;

import '../../models/atom.dart';
import '../../models/bond.dart';
import '../constants/covalent_radii.dart';

/// Finds covalent bonds from atom distances, for files that list atoms but
/// not bonds (full PDB entries). Two atoms are bonded when they are closer
/// than the sum of their covalent radii plus [tolerance].
///
/// Atoms are binned into a grid of cells as wide as the longest possible
/// bond, so each atom is only compared with atoms in its 27 neighbouring
/// cells: linear time instead of comparing every pair.
class BondPerception {
  BondPerception._();

  static const double tolerance = 0.45;
  static const double minDistance = 0.4;

  static List<Bond> perceive(List<Atom> atoms) {
    if (atoms.length < 2) return [];
    final radii = [for (final a in atoms) CovalentRadii.of(a.symbol)];
    final maxRadius = radii.reduce(math.max);
    final cell = 2 * maxRadius + tolerance;

    final grid = <int, List<int>>{};
    int key(int x, int y, int z) =>
        ((x & 0x3ff) << 20) | ((y & 0x3ff) << 10) | (z & 0x3ff);
    final cx = List<int>.filled(atoms.length, 0);
    final cy = List<int>.filled(atoms.length, 0);
    final cz = List<int>.filled(atoms.length, 0);
    for (var i = 0; i < atoms.length; i++) {
      final p = atoms[i].position;
      cx[i] = (p.x / cell).floor();
      cy[i] = (p.y / cell).floor();
      cz[i] = (p.z / cell).floor();
      grid.putIfAbsent(key(cx[i], cy[i], cz[i]), () => []).add(i);
    }

    final bonds = <Bond>[];
    for (var i = 0; i < atoms.length; i++) {
      final a = atoms[i];
      for (var dx = -1; dx <= 1; dx++) {
        for (var dy = -1; dy <= 1; dy++) {
          for (var dz = -1; dz <= 1; dz++) {
            final bucket = grid[key(cx[i] + dx, cy[i] + dy, cz[i] + dz)];
            if (bucket == null) continue;
            for (final j in bucket) {
              if (j <= i) continue;
              final b = atoms[j];
              if (!_mayBond(a, b)) continue;
              final limit = radii[i] + radii[j] + tolerance;
              final d2 = a.position.distanceToSquared(b.position);
              if (d2 < limit * limit && d2 > minDistance * minDistance) {
                bonds.add(Bond(atom1: a, atom2: b));
              }
            }
          }
        }
      }
    }
    return bonds;
  }

  /// Skips pairs that are close but never covalently bonded in a model:
  /// hydrogens only bond within their own residue, two oxygens are
  /// never bonded (peroxides are vanishingly rare in the PDB, while the
  /// two oxygens of a carboxylate or phosphate in an old, imprecise
  /// model can sit close enough to look bonded), and alternate
  /// conformations were already dropped by the parser.
  static bool _mayBond(Atom a, Atom b) {
    if ((a.isHydrogen || b.isHydrogen) && a.residue != b.residue) return false;
    if (a.isHydrogen && b.isHydrogen) return false;
    if (a.symbol.toUpperCase() == 'O' && b.symbol.toUpperCase() == 'O') {
      return false;
    }
    return true;
  }
}
