import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:swifty_protein/core/services/cif_parser.dart';

void main() {
  test('Parse real CIF from RCSB (001)', () async {
    final response = await http.get(Uri.parse('https://files.rcsb.org/ligands/view/001.cif'));
    expect(response.statusCode, 200);

    final molecule = CifParser.parse(response.body);
    expect(molecule.id, '001');
    expect(molecule.atoms.isNotEmpty, true);
    expect(molecule.bonds.isNotEmpty, true);
    expect(molecule.formula.contains('C35'), true);
  });

  test('Parse real CIF from RCSB (HEM)', () async {
    final response = await http.get(Uri.parse('https://files.rcsb.org/ligands/view/HEM.cif'));
    expect(response.statusCode, 200);

    final molecule = CifParser.parse(response.body);
    expect(molecule.id, 'HEM');
    expect(molecule.atoms.isNotEmpty, true);
    expect(molecule.bonds.isNotEmpty, true);
  });
}
