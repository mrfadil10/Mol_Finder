import 'package:vector_math/vector_math_64.dart';

import '../../models/atom.dart';
import '../../models/molecule.dart';
import '../../models/residue.dart';
import 'bond_perception.dart';
import 'cif_reader.dart';

/// Parser for full PDB entries in mmCIF format (`files.rcsb.org/download/`).
///
/// Reads the first model of `_atom_site`, keeping one alternate conformation
/// per atom, groups atoms into residues and chains, applies the helices
/// (`_struct_conf`) and strands (`_struct_sheet_range`) the depositors
/// assigned, and finds bonds from distances.
class StructureParser {
  StructureParser._();

  static const _waterNames = {'HOH', 'WAT', 'DOD', 'H2O'};
  static const _aminoAcids = {
    'ALA', 'ARG', 'ASN', 'ASP', 'CYS', 'GLN', 'GLU', 'GLY', 'HIS', 'ILE', //
    'LEU', 'LYS', 'MET', 'PHE', 'PRO', 'SER', 'THR', 'TRP', 'TYR', 'VAL',
    'MSE', 'SEC', 'PYL', 'UNK',
  };
  static const _nucleotides = {
    'DA',
    'DC',
    'DG',
    'DT',
    'DU',
    'DI',
    'A',
    'C',
    'G',
    'U',
    'I',
    'N',
  };

  /// Throws [FormatException] if the file has no atoms.
  static Molecule parse(String content, {String defaultId = 'XXXX'}) {
    final doc = CifDocument.parse(content);
    final sites = doc['atom_site'];
    if (sites == null || sites.rowCount == 0) {
      throw const FormatException('No atoms found in this entry');
    }

    final atoms = <Atom>[];
    final residues = <Residue>[];
    final polymerByKey = <String, Residue>{};
    Residue? current;
    String? currentKey;
    String? firstModel;

    final cGroup = sites.column('group_PDB');
    final cSymbol = sites.column('type_symbol');
    final cName = sites.column('label_atom_id');
    final cAlt = sites.column('label_alt_id');
    final cComp = sites.column('label_comp_id');
    final cAsym = sites.column('label_asym_id');
    final cSeq = sites.column('label_seq_id');
    final cX = sites.column('Cartn_x');
    final cY = sites.column('Cartn_y');
    final cZ = sites.column('Cartn_z');
    final cAuthSeq = sites.column('auth_seq_id');
    final cAuthAsym = sites.column('auth_asym_id');
    final cIns = sites.column('pdbx_PDB_ins_code');
    final cModel = sites.column('pdbx_PDB_model_num');
    if ([cSymbol, cName, cComp, cAsym, cX, cY, cZ].contains(null)) {
      throw const FormatException('Missing _atom_site columns');
    }

    String v(int row, int? col) => col == null ? '.' : sites.value(row, col);
    bool missing(String s) => s == '.' || s == '?';

    for (var r = 0; r < sites.rowCount; r++) {
      final model = v(r, cModel);
      firstModel ??= model;
      if (model != firstModel) break; // NMR ensembles: first model only

      final alt = v(r, cAlt);
      if (!missing(alt) && alt != 'A' && alt != '1') continue;

      final x = double.tryParse(v(r, cX));
      final y = double.tryParse(v(r, cY));
      final z = double.tryParse(v(r, cZ));
      if (x == null || y == null || z == null) continue;

      final comp = v(r, cComp);
      final asym = v(r, cAsym);
      final seq = v(r, cSeq);
      final authSeq = v(r, cAuthSeq);
      final ins = v(r, cIns);
      final key = '$asym|$seq|$authSeq|$ins|$comp';

      if (key != currentKey) {
        currentKey = key;
        final number = missing(ins) ? authSeq : '$authSeq$ins';
        current = Residue(
          name: comp,
          chainId: missing(v(r, cAuthAsym)) ? asym : v(r, cAuthAsym),
          number: number,
          kind: _kindOf(comp, polymer: !missing(seq), het: v(r, cGroup)),
        );
        residues.add(current);
        if (current.isPolymer) polymerByKey['$asym|$seq'] = current;
      }

      final atom = Atom(
        id: v(r, cName),
        symbol: _normalizeSymbol(v(r, cSymbol)),
        position: Vector3(x, y, z),
        residue: current,
      );
      current!.atoms.add(atom);
      atoms.add(atom);
    }

    if (atoms.isEmpty) {
      throw const FormatException('No atoms found in this entry');
    }

    _applySecondaryStructure(doc, polymerByKey);

    final chains = _buildChains(residues);
    final bonds = BondPerception.perceive(
      atoms.where((a) => a.residue?.kind != ResidueKind.water).toList(),
    );

    final struct = doc['struct'];
    final entry = doc['entry'];
    return Molecule(
      id: entry?.single('id') ?? defaultId,
      name: _tidyTitle(struct?.single('title') ?? ''),
      formula: '',
      atoms: atoms,
      bonds: bonds,
      kind: MoleculeKind.structure,
      chains: chains,
      ligands: [
        for (final r in residues)
          if (r.kind == ResidueKind.ligand) r,
      ],
    );
  }

  static ResidueKind _kindOf(
    String comp, {
    required bool polymer,
    required String het,
  }) {
    if (_waterNames.contains(comp)) return ResidueKind.water;
    if (polymer) {
      if (_nucleotides.contains(comp)) return ResidueKind.nucleic;
      return ResidueKind.protein; // incl. modified amino acids
    }
    // Some older files have polymer residues without label_seq_id.
    if (het == 'ATOM' && _aminoAcids.contains(comp)) {
      return ResidueKind.protein;
    }
    if (het == 'ATOM' && _nucleotides.contains(comp)) {
      return ResidueKind.nucleic;
    }
    return ResidueKind.ligand;
  }

  /// `Fe` and `FE` both appear in files; the rest of the app uses capitals.
  static String _normalizeSymbol(String s) => s.toUpperCase();

  static void _applySecondaryStructure(
    CifDocument doc,
    Map<String, Residue> polymerByKey,
  ) {
    void mark(CifCategory? table, SecondaryStructure type, {String? only}) {
      if (table == null) return;
      for (var r = 0; r < table.rowCount; r++) {
        if (only != null &&
            !(table.get(r, 'conf_type_id') ?? '').startsWith(only)) {
          continue;
        }
        final begAsym = table.get(r, 'beg_label_asym_id');
        final endAsym = table.get(r, 'end_label_asym_id');
        final beg = int.tryParse(table.get(r, 'beg_label_seq_id') ?? '');
        final end = int.tryParse(table.get(r, 'end_label_seq_id') ?? '');
        if (begAsym == null || beg == null || end == null) continue;
        if (endAsym != null && endAsym != begAsym) continue;
        for (var s = beg; s <= end; s++) {
          polymerByKey['$begAsym|$s']?.secondaryStructure = type;
        }
      }
    }

    mark(doc['struct_conf'], SecondaryStructure.helix, only: 'HELX');
    mark(doc['struct_sheet_range'], SecondaryStructure.sheet);
  }

  /// Groups consecutive polymer residues by chain, in file order.
  static List<Chain> _buildChains(List<Residue> residues) {
    final chains = <Chain>[];
    for (final r in residues) {
      if (!r.isPolymer) continue;
      final last = chains.isEmpty ? null : chains.last;
      if (last != null &&
          last.id == r.chainId &&
          last.residues.last.kind == r.kind) {
        r.indexInChain = last.residues.length;
        last.residues.add(r);
      } else {
        chains.add(Chain(r.chainId, [r]));
      }
    }
    return chains;
  }

  /// Titles are often all capitals; keep them as written but collapse the
  /// line breaks of multi-line text fields.
  static String _tidyTitle(String title) =>
      title.replaceAll(RegExp(r'\s+'), ' ').trim();
}
