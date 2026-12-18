import 'package:vector_math/vector_math_64.dart';

import '../../models/atom.dart';
import '../../models/bond.dart';
import '../../models/molecule.dart';
import 'cif_reader.dart';

/// Parser for chemical component (ligand) files, such as those served by
/// the RCSB Chemical Component Dictionary: `_chem_comp`, `_chem_comp_atom`
/// and `_chem_comp_bond`.
class CifParser {
  CifParser._();

  /// Throws [FormatException] if the file has no usable atoms.
  static Molecule parse(String content, {String defaultId = 'LIG'}) {
    if (content.trim().isEmpty) {
      throw const FormatException('Empty CIF file');
    }
    final doc = CifDocument.parse(content);

    final comp = doc['chem_comp'];
    final atoms = _parseAtoms(doc['chem_comp_atom']);
    if (atoms.isEmpty) {
      throw const FormatException('No valid atomic coordinates found in CIF');
    }
    final bonds = _parseBonds(doc['chem_comp_bond'], {
      for (final a in atoms) a.id: a,
    });

    return Molecule(
      id: comp?.single('id') ?? defaultId,
      name: comp?.single('name') ?? '',
      formula: comp?.single('formula') ?? '',
      formulaWeight:
          double.tryParse(comp?.single('formula_weight') ?? '') ?? 0.0,
      atoms: atoms,
      bonds: bonds,
    );
  }

  static List<Atom> _parseAtoms(CifCategory? table) {
    if (table == null) return [];
    final atoms = <Atom>[];
    for (var r = 0; r < table.rowCount; r++) {
      final id = table.get(r, 'atom_id');
      final symbol = table.get(r, 'type_symbol');
      if (id == null || symbol == null) continue;

      // Experimental model coordinates, else the idealized ones.
      var position = _vector(
        table,
        r,
        'model_Cartn_x',
        'model_Cartn_y',
        'model_Cartn_z',
      );
      position ??= _vector(
        table,
        r,
        'pdbx_model_Cartn_x_ideal',
        'pdbx_model_Cartn_y_ideal',
        'pdbx_model_Cartn_z_ideal',
      );
      if (position == null) continue;

      atoms.add(
        Atom(
          id: id,
          symbol: symbol,
          position: position,
          charge: double.tryParse(table.get(r, 'charge') ?? '') ?? 0.0,
          isAromatic: table.get(r, 'pdbx_aromatic_flag')?.toUpperCase() == 'Y',
        ),
      );
    }
    return atoms;
  }

  static List<Bond> _parseBonds(CifCategory? table, Map<String, Atom> byId) {
    if (table == null) return [];
    final bonds = <Bond>[];
    for (var r = 0; r < table.rowCount; r++) {
      final a = byId[table.get(r, 'atom_id_1')];
      final b = byId[table.get(r, 'atom_id_2')];
      if (a == null || b == null) continue;
      bonds.add(
        Bond(
          atom1: a,
          atom2: b,
          order: BondOrder.fromString(table.get(r, 'value_order') ?? ''),
          isAromatic: table.get(r, 'pdbx_aromatic_flag')?.toUpperCase() == 'Y',
        ),
      );
    }
    return bonds;
  }

  static Vector3? _vector(
    CifCategory table,
    int row,
    String x,
    String y,
    String z,
  ) {
    final vx = double.tryParse(table.get(row, x) ?? '');
    final vy = double.tryParse(table.get(row, y) ?? '');
    final vz = double.tryParse(table.get(row, z) ?? '');
    if (vx == null || vy == null || vz == null) return null;
    return Vector3(vx, vy, vz);
  }
}
