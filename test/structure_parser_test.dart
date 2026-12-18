import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/structure_parser.dart';
import 'package:swifty_protein/models/atom.dart';
import 'package:swifty_protein/models/molecule.dart';
import 'package:swifty_protein/models/residue.dart';

/// Fixtures are unmodified entries from https://files.rcsb.org/download/.
Molecule _entry(String id) =>
    StructureParser.parse(File('test/fixtures/$id.cif').readAsStringSync());

bool _bonded(Molecule m, Atom a, Atom b) => m.bonds.any(
  (x) =>
      (identical(x.atom1, a) && identical(x.atom2, b)) ||
      (identical(x.atom1, b) && identical(x.atom2, a)),
);

void main() {
  group('4HHB hemoglobin', () {
    final m = _entry('4HHB');

    test('metadata and chains', () {
      expect(m.id, '4HHB');
      expect(m.kind, MoleculeKind.structure);
      expect(m.name, contains('DEOXYHAEMOGLOBIN'));
      expect(m.chains.map((c) => c.id), ['A', 'B', 'C', 'D']);
      expect(m.chains.map((c) => c.residues.length), [141, 146, 141, 146]);
      expect(m.chains.every((c) => c.kind == ResidueKind.protein), isTrue);
    });

    test('four hemes, each iron bonded to the porphyrin', () {
      final hemes = m.ligands.where((l) => l.name == 'HEM').toList();
      expect(hemes, hasLength(4));
      for (final heme in hemes) {
        final iron = heme.atom('FE')!;
        for (final n in ['NA', 'NB', 'NC', 'ND']) {
          expect(_bonded(m, iron, heme.atom(n)!), isTrue, reason: n);
        }
      }
    });

    test('helices from _struct_conf', () {
      final a = m.chains.first.residues;
      expect(
        a.where((r) => r.secondaryStructure == SecondaryStructure.helix),
        hasLength(greaterThan(100)),
      );
    });

    test('residues use author numbering', () {
      final his87 = m.chains.first.residues.firstWhere((r) => r.number == '87');
      expect(his87.name, 'HIS'); // the proximal histidine
    });

    test('water is kept out of the framing bounds', () {
      final waters = m.atoms.where((a) => a.residue?.kind == ResidueKind.water);
      expect(waters, isNotEmpty);
      expect(m.boundingRadius, lessThan(45));
    });
  });

  group('1HSG HIV-1 protease + indinavir', () {
    final m = _entry('1HSG');

    test('two chains with β-strands, one MK1 ligand', () {
      expect(m.chains, hasLength(2));
      expect(m.ligands.map((l) => l.name), ['MK1']);
      final strands = m.chains.first.residues.where(
        (r) => r.secondaryStructure == SecondaryStructure.sheet,
      );
      expect(strands, isNotEmpty);
    });

    test('ligand reports the author chain, not the label chain', () {
      expect(m.ligands.single.chainId, 'B');
      expect(m.ligands.single.number, '902');
    });

    test('peptide bonds connect consecutive residues', () {
      final res = m.chains.first.residues;
      for (var i = 0; i + 1 < 10; i++) {
        expect(
          _bonded(m, res[i].atom('C')!, res[i + 1].atom('N')!),
          isTrue,
          reason: '${res[i]} → ${res[i + 1]}',
        );
      }
    });

    test('no bonds longer than covalent distances', () {
      for (final b in m.bonds) {
        expect(b.length, lessThan(3.0), reason: '$b');
      }
    });
  });

  test('1BNA: two DNA strands', () {
    final m = _entry('1BNA');
    expect(m.chains, hasLength(2));
    expect(m.chains.every((c) => c.kind == ResidueKind.nucleic), isTrue);
    expect(m.chains.first.residues.first.name, 'DC');
  });

  test('1CRN: disulfide bridges are found', () {
    final m = _entry('1CRN');
    final disulfides = m.bonds.where(
      (b) =>
          b.atom1.symbol == 'S' &&
          b.atom2.symbol == 'S' &&
          b.atom1.residue != b.atom2.residue,
    );
    expect(disulfides, hasLength(3)); // crambin has three
  });

  group('syntax', () {
    const header = '''
data_TEST
_entry.id TEST
loop_
_atom_site.group_PDB
_atom_site.type_symbol
_atom_site.label_atom_id
_atom_site.label_alt_id
_atom_site.label_comp_id
_atom_site.label_asym_id
_atom_site.label_seq_id
_atom_site.Cartn_x
_atom_site.Cartn_y
_atom_site.Cartn_z
_atom_site.auth_seq_id
_atom_site.auth_asym_id
_atom_site.pdbx_PDB_model_num
''';

    test('keeps one alternate conformation', () {
      final m = StructureParser.parse('''
${header}ATOM C CA A GLY A 1 0 0 0 1 A 1
ATOM C CA B GLY A 1 0.3 0 0 1 A 1
''');
      expect(m.atoms, hasLength(1));
    });

    test('reads only the first model of an NMR ensemble', () {
      final m = StructureParser.parse('''
${header}ATOM C CA . GLY A 1 0 0 0 1 A 1
ATOM C CA . GLY A 1 5 5 5 1 A 2
''');
      expect(m.atoms, hasLength(1));
    });

    test('rejects files without atoms', () {
      expect(
        () => StructureParser.parse('data_X\n_entry.id X\n'),
        throwsFormatException,
      );
    });
  });
}
