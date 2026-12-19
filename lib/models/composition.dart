import '../core/constants/atomic_masses.dart';
import 'bond.dart';
import 'molecule.dart';
import 'residue.dart';

/// What a molecule is made of, for the composition panel.
class Composition {
  /// Atoms per element, most common first (water excluded).
  final List<MapEntry<String, int>> elements;
  final Map<BondOrder, int> bondOrders;
  final int atomCount;
  final int waterCount;

  /// Hill-notation formula of the atoms present (water excluded).
  final String formula;

  /// Sum of atomic weights of the atoms present, or null if an element's
  /// weight is unknown.
  final double? mass;

  final bool hasHydrogens;

  // Full entries only.
  final List<Chain> chains;
  final Map<SecondaryStructure, int> secondaryStructure;
  final Map<String, int> ligands;

  const Composition._({
    required this.elements,
    required this.bondOrders,
    required this.atomCount,
    required this.waterCount,
    required this.formula,
    required this.mass,
    required this.hasHydrogens,
    required this.chains,
    required this.secondaryStructure,
    required this.ligands,
  });

  factory Composition.of(Molecule molecule) {
    final counts = <String, int>{};
    var water = 0;
    for (final a in molecule.atoms) {
      if (a.residue?.kind == ResidueKind.water) {
        if (a.symbol == 'O') water++;
        continue;
      }
      counts[a.symbol] = (counts[a.symbol] ?? 0) + 1;
    }

    double? mass = 0;
    for (final e in counts.entries) {
      final m = AtomicMasses.of(e.key);
      mass = (m == null || mass == null) ? null : mass + m * e.value;
    }

    final orders = <BondOrder, int>{};
    if (molecule.kind == MoleculeKind.ligand) {
      for (final b in molecule.bonds) {
        orders[b.order] = (orders[b.order] ?? 0) + 1;
      }
    }

    final ss = <SecondaryStructure, int>{};
    for (final c in molecule.chains) {
      if (c.kind != ResidueKind.protein) continue;
      for (final r in c.residues) {
        ss[r.secondaryStructure] = (ss[r.secondaryStructure] ?? 0) + 1;
      }
    }

    final ligands = <String, int>{};
    for (final l in molecule.ligands) {
      ligands[l.name] = (ligands[l.name] ?? 0) + 1;
    }

    final elements = counts.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    return Composition._(
      elements: elements,
      bondOrders: orders,
      atomCount: counts.values.fold(0, (a, b) => a + b),
      waterCount: water,
      formula: hillFormula(counts),
      mass: mass,
      hasHydrogens: counts.containsKey('H') || counts.containsKey('D'),
      chains: molecule.chains,
      secondaryStructure: ss,
      ligands: ligands,
    );
  }

  /// Hill notation: carbon, then hydrogen, then the rest alphabetically;
  /// without carbon, everything alphabetically. Symbols are written in
  /// title case (Fe, Cl).
  static String hillFormula(Map<String, int> counts) {
    String title(String s) =>
        s.isEmpty ? s : s[0].toUpperCase() + s.substring(1).toLowerCase();
    final keys = counts.keys.toList()..sort();
    final ordered = counts.containsKey('C')
        ? [
            'C',
            if (counts.containsKey('H')) 'H',
            ...keys.where((k) => k != 'C' && k != 'H'),
          ]
        : keys;
    return ordered
        .map((k) => counts[k] == 1 ? title(k) : '${title(k)}${counts[k]}')
        .join(' ');
  }
}
