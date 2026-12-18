import 'package:flutter/material.dart';
import 'package:vector_math/vector_math_64.dart';

import '../core/constants/cpk_colors.dart';
import 'residue.dart';

class Atom {
  final String id;
  final String symbol;
  final Vector3 position;
  final double charge;
  final bool isAromatic;

  /// The residue this atom belongs to, for atoms of a full PDB entry.
  /// Null for standalone ligands.
  Residue? residue;

  Atom({
    required this.id,
    required this.symbol,
    required this.position,
    this.charge = 0.0,
    this.isAromatic = false,
    this.residue,
  });

  bool get isHydrogen => symbol == 'H' || symbol == 'D';

  Color get cpkColor => CpkColors.getColor(symbol);
  double get vdwRadius => CpkColors.getVdwRadius(symbol);
  String get elementName => CpkColors.getElementName(symbol);

  double get x => position.x;
  double get y => position.y;
  double get z => position.z;

  @override
  String toString() => 'Atom(id: $id, symbol: $symbol, pos: $position)';
}
