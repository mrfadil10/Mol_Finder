import 'package:vector_math/vector_math_64.dart';

import 'atom.dart';

enum SecondaryStructure { helix, sheet, coil }

enum ResidueKind {
  /// Amino acid in a protein chain.
  protein,

  /// Nucleotide in a DNA or RNA chain.
  nucleic,

  /// Small molecule bound to the structure: drug, cofactor, ion...
  ligand,
  water,
}

class Residue {
  /// Three-letter code, e.g. `HIS`, `HEM`, `HOH`.
  final String name;

  /// Chain identifier as authors and papers use it (`auth_asym_id`).
  final String chainId;

  /// Residue number as authors and papers use it (`auth_seq_id`).
  final String number;

  final ResidueKind kind;
  final List<Atom> atoms = [];
  SecondaryStructure secondaryStructure = SecondaryStructure.coil;

  /// Position along its chain, from 0. Set for polymer residues.
  int indexInChain = 0;

  Residue({
    required this.name,
    required this.chainId,
    required this.number,
    required this.kind,
  });

  bool get isPolymer =>
      kind == ResidueKind.protein || kind == ResidueKind.nucleic;

  /// The first atom named [atomName], or null.
  Atom? atom(String atomName) {
    for (final a in atoms) {
      if (a.id == atomName) return a;
    }
    return null;
  }

  Vector3 get center {
    final c = Vector3.zero();
    for (final a in atoms) {
      c.add(a.position);
    }
    return atoms.isEmpty ? c : c.scaled(1 / atoms.length);
  }

  String get label => '$name $number';

  @override
  String toString() => 'Residue($name $chainId$number)';
}

class Chain {
  final String id;
  final List<Residue> residues;

  Chain(this.id, this.residues);

  ResidueKind get kind =>
      residues.isEmpty ? ResidueKind.protein : residues.first.kind;
}
