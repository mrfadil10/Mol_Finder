import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../../models/molecule.dart';
import '../platform/ligand_cache.dart';
import '../platform/ligand_cache_factory.dart';
import 'api_service.dart';
import 'structure_parser.dart';

/// Downloads full PDB entries from RCSB as mmCIF.
class StructureService {
  StructureService._();

  static const String baseUrl = 'https://files.rcsb.org/download';
  static const Duration timeout = Duration(seconds: 45);

  /// Entries above this many atoms are refused: they would take too long to
  /// download and draw on a phone.
  static const int maxAtoms = 150000;

  static final LigandCache _cache = createLigandCache();
  static final _idPattern = RegExp(r'^[0-9][A-Z0-9]{3}$');

  static bool isValidId(String id) =>
      _idPattern.hasMatch(id.trim().toUpperCase());

  static Future<Molecule> fetch(String pdbId) async {
    final id = pdbId.trim().toUpperCase();
    if (!isValidId(id)) {
      throw const ApiException(
        'PDB IDs are 4 characters starting with a digit, like 4HHB.',
      );
    }
    final cacheKey = 'entry_$id';

    String? body;
    try {
      body = await _cache.read(cacheKey);
    } catch (_) {}

    if (body == null || body.isEmpty) {
      try {
        final response = await http
            .get(Uri.parse('$baseUrl/$id.cif'))
            .timeout(timeout);
        if (response.statusCode == 404) {
          throw ApiException('No PDB entry named $id.', 404);
        }
        if (response.statusCode != 200) {
          throw ApiException(
            'Failed to load $id. Server returned HTTP ${response.statusCode}.',
            response.statusCode,
          );
        }
        body = response.body;
      } on TimeoutException {
        throw const ApiException('Request timeout. Please try again.');
      } on http.ClientException {
        throw const ApiException(
          'No internet connection. Please check your network.',
        );
      }
      await _cache.write(cacheKey, body).catchError((_) {});
    }

    final Molecule molecule;
    try {
      molecule = await compute(_parse, (body, id));
    } on FormatException catch (e) {
      await _cache.delete(cacheKey).catchError((_) {});
      throw ApiException('Could not read $id: ${e.message}');
    }
    if (molecule.atoms.length > maxAtoms) {
      throw ApiException(
        '$id has ${molecule.atoms.length} atoms; the limit is $maxAtoms.',
      );
    }
    return molecule;
  }

  static Molecule _parse((String, String) input) =>
      StructureParser.parse(input.$1, defaultId: input.$2);
}
