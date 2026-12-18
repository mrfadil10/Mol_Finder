import 'dart:async';

import 'package:http/http.dart' as http;

import '../../models/molecule.dart';
import '../platform/ligand_cache.dart';
import '../platform/ligand_cache_factory.dart';
import 'cif_parser.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  const ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiService {
  static const Duration timeoutDuration = Duration(seconds: 15);
  static const String baseUrl = 'https://files.rcsb.org/ligands/view';

  static final LigandCache _cache = createLigandCache();

  /// Loads a ligand from the local cache, or downloads it from RCSB and
  /// caches it.
  static Future<Molecule> fetchMolecule(String ligandId) async {
    final id = ligandId.trim().toUpperCase();

    final cached = await _readCache(id);
    if (cached != null) {
      try {
        return CifParser.parse(cached, defaultId: id);
      } on FormatException {
        await _cache.delete(id).catchError((_) {}); // corrupted: re-download
      }
    }

    final String body;
    try {
      final response = await http
          .get(Uri.parse('$baseUrl/$id.cif'))
          .timeout(timeoutDuration);
      if (response.statusCode == 404) {
        throw const ApiException(
          'Ligand not found (404). This ligand may not exist in the database.',
          404,
        );
      }
      if (response.statusCode != 200) {
        throw ApiException(
          'Failed to load ligand. Server returned HTTP ${response.statusCode}.',
          response.statusCode,
        );
      }
      body = response.body;
    } on TimeoutException {
      throw const ApiException('Request timeout. Please try again.');
    } on http.ClientException {
      // Covers no connection on every platform (wraps SocketException on
      // native, a failed fetch on the web).
      throw const ApiException(
        'No internet connection. Please check your network.',
      );
    }

    final Molecule molecule;
    try {
      molecule = CifParser.parse(body, defaultId: id);
    } on FormatException {
      throw const ApiException(
        'Failed to parse ligand data. The file may be corrupted.',
      );
    }
    await _cache.write(id, body).catchError((_) {});
    return molecule;
  }

  static Future<String?> _readCache(String id) async {
    try {
      final content = await _cache.read(id);
      return (content == null || content.isEmpty) ? null : content;
    } catch (_) {
      return null;
    }
  }

  /// Deletes every cached ligand file.
  static Future<void> clearCache() => _cache.clear().catchError((_) {});
}
