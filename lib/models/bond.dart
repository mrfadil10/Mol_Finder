import 'atom.dart';

enum BondOrder {
  single,
  double,
  triple,
  quadruple,
  aromatic,
  other;

  static BondOrder fromString(String str) {
    switch (str.toUpperCase().trim()) {
      case 'SING':
      case '1':
        return BondOrder.single;
      case 'DOUB':
      case '2':
        return BondOrder.double;
      case 'TRIP':
      case '3':
        return BondOrder.triple;
      case 'QUAD':
      case '4':
        return BondOrder.quadruple;
      case 'AROM':
        return BondOrder.aromatic;
      default:
        return BondOrder.single;
    }
  }

  int get numericValue {
    switch (this) {
      case BondOrder.single:
        return 1;
      case BondOrder.double:
        return 2;
      case BondOrder.triple:
        return 3;
      case BondOrder.quadruple:
        return 4;
      case BondOrder.aromatic:
        return 1;
      case BondOrder.other:
        return 1;
    }
  }

  String get label {
    switch (this) {
      case BondOrder.single:
        return 'Single';
      case BondOrder.double:
        return 'Double';
      case BondOrder.triple:
        return 'Triple';
      case BondOrder.quadruple:
        return 'Quadruple';
      case BondOrder.aromatic:
        return 'Aromatic';
      case BondOrder.other:
        return 'Other';
    }
  }
}

class Bond {
  final Atom atom1;
  final Atom atom2;
  final BondOrder order;
  final bool isAromatic;

  Bond({
    required this.atom1,
    required this.atom2,
    this.order = BondOrder.single,
    this.isAromatic = false,
  });

  /// Bond length in Angstroms (Å)
  double get length => atom1.position.distanceTo(atom2.position);

  @override
  String toString() => 'Bond(${atom1.id} - ${atom2.id}, order: ${order.name})';
}
