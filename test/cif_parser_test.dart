import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:swifty_protein/core/services/cif_parser.dart';
import 'package:swifty_protein/models/bond.dart';

/// Fixtures are unmodified files from https://files.rcsb.org/ligands/view/,
/// so these tests run offline.
String _fixture(String id) => File('test/fixtures/$id.cif').readAsStringSync();

void main() {
  group('RCSB fixtures', () {
    test('001', () {
      final molecule = CifParser.parse(_fixture('001'));
      expect(molecule.id, '001');
      expect(molecule.atoms, isNotEmpty);
      expect(molecule.bonds, isNotEmpty);
      expect(molecule.formula, contains('C35'));
    });

    test('HEM: iron is parsed and bonded', () {
      final molecule = CifParser.parse(_fixture('HEM'));
      expect(molecule.id, 'HEM');
      expect(molecule.elementCounts['FE'], 1);
      expect(
        molecule.bonds.where(
          (b) => b.atom1.symbol == 'FE' || b.atom2.symbol == 'FE',
        ),
        isNotEmpty,
      );
    });

    test('ATP: quoted names and primed atom IDs', () {
      final molecule = CifParser.parse(_fixture('ATP'));
      expect(molecule.name, "ADENOSINE-5'-TRIPHOSPHATE");
      expect(molecule.formula, 'C10 H16 N5 O13 P3');
      expect(molecule.atoms.length, 47);
      expect(molecule.getAtomById("O5'"), isNotNull);
      expect(molecule.getAtomById("C4'"), isNotNull);
      // Every bond row refers to atoms that exist.
      expect(molecule.bonds.length, 49);
    });

    test('bond orders are read', () {
      final molecule = CifParser.parse(_fixture('ATP'));
      final orders = molecule.bonds.map((b) => b.order).toSet();
      expect(orders, containsAll([BondOrder.single, BondOrder.double]));
    });
  });

  group('CIF syntax', () {
    const header = '''
data_TST
_chem_comp.id TST
''';
    const atomLoop = '''
loop_
_chem_comp_atom.comp_id
_chem_comp_atom.atom_id
_chem_comp_atom.type_symbol
_chem_comp_atom.model_Cartn_x
_chem_comp_atom.model_Cartn_y
_chem_comp_atom.model_Cartn_z
TST C1 C 0.0 0.0 0.0
TST "C1'" C 1.5 0.0 0.0
''';

    test('a quote only closes a string when followed by whitespace', () {
      final molecule = CifParser.parse('''
${header}_chem_comp.name 'N,N'-dimethylformamide'
$atomLoop''');
      expect(molecule.name, "N,N'-dimethylformamide");
      expect(molecule.atoms.length, 2);
    });

    test('# inside a bare word is not a comment', () {
      final molecule = CifParser.parse('''
${header}_chem_comp.formula C#N   # a real comment
$atomLoop''');
      expect(molecule.formula, 'C#N');
    });

    test('multi-line text fields', () {
      final molecule = CifParser.parse('''
${header}_chem_comp.name
;A long name
that wraps
;
$atomLoop''');
      expect(molecule.name, 'A long name\nthat wraps');
      expect(molecule.atoms.length, 2);
    });

    test('a quoted value starting with _ is data, not a tag', () {
      final molecule = CifParser.parse('''
$header
loop_
_chem_comp_atom.atom_id
_chem_comp_atom.type_symbol
_chem_comp_atom.model_Cartn_x
_chem_comp_atom.model_Cartn_y
_chem_comp_atom.model_Cartn_z
'_A1' C 0 0 0
A2 O 1 0 0
''');
      expect(molecule.atoms.map((a) => a.id), ['_A1', 'A2']);
    });

    test('falls back to ideal coordinates when model ones are missing', () {
      final molecule = CifParser.parse('''
$header
loop_
_chem_comp_atom.atom_id
_chem_comp_atom.type_symbol
_chem_comp_atom.model_Cartn_x
_chem_comp_atom.model_Cartn_y
_chem_comp_atom.model_Cartn_z
_chem_comp_atom.pdbx_model_Cartn_x_ideal
_chem_comp_atom.pdbx_model_Cartn_y_ideal
_chem_comp_atom.pdbx_model_Cartn_z_ideal
A1 C ? ? ? 1.0 2.0 3.0
''');
      final atom = molecule.atoms.single;
      expect([atom.x, atom.y, atom.z], [1.0, 2.0, 3.0]);
    });

    test('single-atom ligands (ions) parse', () {
      // Regression: a bounding radius under 1 Å used to throw.
      final molecule = CifParser.parse('''
$header
loop_
_chem_comp_atom.atom_id
_chem_comp_atom.type_symbol
_chem_comp_atom.model_Cartn_x
_chem_comp_atom.model_Cartn_y
_chem_comp_atom.model_Cartn_z
ZN ZN 0 0 0
''');
      expect(molecule.atoms.single.symbol, 'ZN');
      expect(molecule.boundingRadius, 1.0);
    });

    test('rejects files without atoms', () {
      expect(() => CifParser.parse(header), throwsFormatException);
      expect(() => CifParser.parse('   '), throwsFormatException);
    });
  });
}
