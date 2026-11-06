import 'package:vector_math/vector_math_64.dart';
import '../../models/atom.dart';
import '../../models/bond.dart';
import '../../models/molecule.dart';

/// High-performance, robust CIF (Chemical Information File) parser.
/// Parses mmCIF / PDBx ligand files according to the IUPAC/IUCr CIF specification.
class CifParser {
  /// Parses the raw string content of a .cif file into a [Molecule].
  /// Throws [FormatException] if the file is invalid or cannot be parsed.
  static Molecule parse(String content, {String defaultId = 'LIG'}) {
    if (content.trim().isEmpty) {
      throw const FormatException('Empty CIF file');
    }

    String ligandId = defaultId;
    String name = '';
    String formula = '';
    double formulaWeight = 0.0;

    final tokens = _tokenize(content);
    int pos = 0;

    final atoms = <Atom>[];
    final atomMap = <String, Atom>{};
    final bonds = <Bond>[];

    while (pos < tokens.length) {
      final token = tokens[pos];

      if (token == 'loop_') {
        pos++;
        // Read header tags
        final headers = <String>[];
        while (pos < tokens.length && tokens[pos].startsWith('_')) {
          headers.add(tokens[pos]);
          pos++;
        }

        if (headers.isEmpty) continue;

        final isAtomLoop = headers.any((h) => h.startsWith('_chem_comp_atom.'));
        final isBondLoop = headers.any((h) => h.startsWith('_chem_comp_bond.'));

        final colCount = headers.length;
        if (colCount == 0) continue;

        final headerMap = <String, int>{};
        for (int i = 0; i < headers.length; i++) {
          headerMap[headers[i]] = i;
        }

        // Read table rows
        while (pos < tokens.length &&
            !tokens[pos].startsWith('_') &&
            tokens[pos] != 'loop_' &&
            tokens[pos] != 'data_' &&
            tokens[pos] != 'stop_') {
          // Check if we have enough tokens for a full row
          if (pos + colCount > tokens.length) {
            break;
          }

          final row = tokens.sublist(pos, pos + colCount);
          pos += colCount;

          if (isAtomLoop) {
            final atom = _parseAtomRow(row, headerMap);
            if (atom != null) {
              atoms.add(atom);
              atomMap[atom.id] = atom;
            }
          } else if (isBondLoop) {
            final bond = _parseBondRow(row, headerMap, atomMap);
            if (bond != null) {
              bonds.add(bond);
            }
          }
        }
      } else if (token.startsWith('_chem_comp.')) {
        final key = token;
        pos++;
        if (pos < tokens.length) {
          final value = tokens[pos];
          pos++;
          if (key == '_chem_comp.id' && value != '?') {
            ligandId = value;
          } else if (key == '_chem_comp.name' && value != '?') {
            name = value;
          } else if (key == '_chem_comp.formula' && value != '?') {
            formula = value;
          } else if (key == '_chem_comp.formula_weight' && value != '?') {
            formulaWeight = double.tryParse(value) ?? 0.0;
          }
        }
      } else {
        pos++;
      }
    }

    if (atoms.isEmpty) {
      throw const FormatException('No valid atomic coordinates found in CIF');
    }

    return Molecule(
      id: ligandId,
      name: name,
      formula: formula,
      formulaWeight: formulaWeight,
      atoms: atoms,
      bonds: bonds,
    );
  }

  static Atom? _parseAtomRow(List<String> row, Map<String, int> headers) {
    final idIdx = headers['_chem_comp_atom.atom_id'];
    final symbolIdx = headers['_chem_comp_atom.type_symbol'];

    if (idIdx == null || symbolIdx == null) return null;

    final id = row[idIdx];
    final symbol = row[symbolIdx];

    // Try Cartn_x/y/z, fallback to ideal x/y/z if missing or '?'
    double? x = _tryGetCoordinate(row, headers, '_chem_comp_atom.model_Cartn_x');
    double? y = _tryGetCoordinate(row, headers, '_chem_comp_atom.model_Cartn_y');
    double? z = _tryGetCoordinate(row, headers, '_chem_comp_atom.model_Cartn_z');

    if (x == null || y == null || z == null) {
      x = _tryGetCoordinate(row, headers, '_chem_comp_atom.pdbx_model_Cartn_x_ideal');
      y = _tryGetCoordinate(row, headers, '_chem_comp_atom.pdbx_model_Cartn_y_ideal');
      z = _tryGetCoordinate(row, headers, '_chem_comp_atom.pdbx_model_Cartn_z_ideal');
    }

    if (x == null || y == null || z == null) return null;

    double charge = 0.0;
    final chargeIdx = headers['_chem_comp_atom.charge'];
    if (chargeIdx != null && chargeIdx < row.length) {
      charge = double.tryParse(row[chargeIdx]) ?? 0.0;
    }

    bool isAromatic = false;
    final aromIdx = headers['_chem_comp_atom.pdbx_aromatic_flag'];
    if (aromIdx != null && aromIdx < row.length) {
      isAromatic = row[aromIdx].toUpperCase() == 'Y';
    }

    return Atom(
      id: id,
      symbol: symbol,
      position: Vector3(x, y, z),
      charge: charge,
      isAromatic: isAromatic,
    );
  }

  static Bond? _parseBondRow(
    List<String> row,
    Map<String, int> headers,
    Map<String, Atom> atomMap,
  ) {
    final id1Idx = headers['_chem_comp_bond.atom_id_1'];
    final id2Idx = headers['_chem_comp_bond.atom_id_2'];
    if (id1Idx == null || id2Idx == null) return null;

    final id1 = row[id1Idx];
    final id2 = row[id2Idx];

    final atom1 = atomMap[id1];
    final atom2 = atomMap[id2];
    if (atom1 == null || atom2 == null) return null;

    BondOrder order = BondOrder.single;
    final orderIdx = headers['_chem_comp_bond.value_order'];
    if (orderIdx != null && orderIdx < row.length) {
      order = BondOrder.fromString(row[orderIdx]);
    }

    bool isAromatic = false;
    final aromIdx = headers['_chem_comp_bond.pdbx_aromatic_flag'];
    if (aromIdx != null && aromIdx < row.length) {
      isAromatic = row[aromIdx].toUpperCase() == 'Y';
    }

    return Bond(
      atom1: atom1,
      atom2: atom2,
      order: order,
      isAromatic: isAromatic,
    );
  }

  static double? _tryGetCoordinate(
    List<String> row,
    Map<String, int> headers,
    String colName,
  ) {
    final idx = headers[colName];
    if (idx != null && idx < row.length) {
      final val = row[idx];
      if (val != '?' && val != '.') {
        return double.tryParse(val);
      }
    }
    return null;
  }

  /// Tokenizes CIF file handling:
  /// - Multiline text starting with ';' on a new line
  /// - Quoted strings: '...' and "..."
  /// - Comments starting with '#'
  /// - Whitespace separation
  static List<String> _tokenize(String text) {
    final tokens = <String>[];
    final len = text.length;
    int i = 0;

    while (i < len) {
      final c = text[i];

      // Handle multiline text block starting with ';' at line beginning
      if (c == ';' && (i == 0 || text[i - 1] == '\n' || text[i - 1] == '\r')) {
        i++; // skip initial ';'
        final start = i;
        while (i < len) {
          if (text[i] == ';' &&
              (i > 0 && (text[i - 1] == '\n' || text[i - 1] == '\r'))) {
            break;
          }
          i++;
        }
        tokens.add(text.substring(start, i).trim());
        if (i < len && text[i] == ';') i++; // skip closing ';'
        continue;
      }

      // Skip whitespace
      if (c == ' ' || c == '\t' || c == '\r' || c == '\n') {
        i++;
        continue;
      }

      // Skip comments
      if (c == '#') {
        while (i < len && text[i] != '\n' && text[i] != '\r') {
          i++;
        }
        continue;
      }

      // Quoted string with double quote
      if (c == '"') {
        i++;
        final start = i;
        while (i < len && text[i] != '"') {
          i++;
        }
        tokens.add(text.substring(start, i));
        if (i < len && text[i] == '"') i++;
        continue;
      }

      // Quoted string with single quote
      if (c == "'") {
        i++;
        final start = i;
        while (i < len && text[i] != "'") {
          i++;
        }
        tokens.add(text.substring(start, i));
        if (i < len && text[i] == "'") i++;
        continue;
      }

      // Regular bareword token
      final start = i;
      while (i < len &&
          text[i] != ' ' &&
          text[i] != '\t' &&
          text[i] != '\r' &&
          text[i] != '\n' &&
          text[i] != '#') {
        i++;
      }
      tokens.add(text.substring(start, i));
    }

    return tokens;
  }
}
