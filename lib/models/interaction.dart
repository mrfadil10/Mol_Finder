import 'package:vector_math/vector_math_64.dart';

import 'atom.dart';
import 'residue.dart';

enum InteractionType {
  hydrogenBond('Hydrogen bond', 'H-bond'),
  saltBridge('Salt bridge', 'Salt bridge'),
  piStacking('π-stacking', 'π-stack'),
  metal('Metal coordination', 'Metal');

  final String label;
  final String shortLabel;
  const InteractionType(this.label, this.shortLabel);
}

/// A non-covalent contact between a ligand and the structure around it.
class Interaction {
  final InteractionType type;

  /// Line ends: atom positions, or ring centers for π-stacking.
  final Vector3 from;
  final Vector3 to;

  /// The ligand side and the partner side (atom, or null for a ring).
  final Atom? ligandAtom;
  final Atom? partnerAtom;
  final Residue partner;

  /// "parallel" / "T-shaped" for π-stacking.
  final String detail;

  Interaction({
    required this.type,
    required this.from,
    required this.to,
    required this.partner,
    this.ligandAtom,
    this.partnerAtom,
    this.detail = '',
  });

  double get distance => from.distanceTo(to);

  /// "A/ASP25 OD1" or "A/PHE82 ring".
  String get partnerLabel =>
      '${partner.chainId}/${partner.name}${partner.number} '
      '${partnerAtom?.id ?? 'ring'}';

  String get ligandLabel => ligandAtom?.id ?? 'ring';
}
