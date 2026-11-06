import 'dart:async';
import 'dart:io';
import 'package:http/http.dart' as http;
import 'package:path_provider/path_provider.dart';
import '../../models/molecule.dart';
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

  /// Directory where cached CIF files are stored
  static Future<Directory> _getCacheDirectory() async {
    final baseDir = await getApplicationDocumentsDirectory();
    final cacheDir = Directory('${baseDir.path}/ligand_cache');
    if (!await cacheDir.exists()) {
      await cacheDir.create(recursive: true);
    }
    return cacheDir;
  }

  /// Fetches a ligand's CIF data.
  /// Checks offline cache first; if not present, fetches from RCSB with timeout.
  static Future<Molecule> fetchMolecule(String ligandId) async {
    final cleanId = ligandId.trim().toUpperCase();
    final cacheDir = await _getCacheDirectory();
    final cachedFile = File('${cacheDir.path}/$cleanId.cif');

    // 1. Check local cache (offline capability)
    if (await cachedFile.exists()) {
      try {
        final content = await cachedFile.readAsString();
        if (content.isNotEmpty) {
          return CifParser.parse(content, defaultId: cleanId);
        }
      } catch (e) {
        // If cached file is corrupted, delete and re-fetch
        await cachedFile.delete().catchError((_) => cachedFile);
      }
    }

    // 2. Fetch from RCSB API
    final url = Uri.parse('$baseUrl/$cleanId.cif');
    String body;

    try {
      final response = await http.get(url).timeout(timeoutDuration);

      if (response.statusCode == 200) {
        body = response.body;
        // Save to cache for offline access
        await cachedFile.writeAsString(body).catchError((_) => cachedFile);
      } else if (response.statusCode == 404) {
        throw const ApiException(
          'Ligand not found (404). This ligand may not exist in the database.',
          404,
        );
      } else {
        throw ApiException(
          'Failed to load ligand. Server returned HTTP ${response.statusCode}.',
          response.statusCode,
        );
      }
    } on TimeoutException {
      throw const ApiException('Request timeout. Please try again.');
    } on SocketException {
      // Check if we have cached copy despite internet failure
      if (await cachedFile.exists()) {
        final content = await cachedFile.readAsString();
        return CifParser.parse(content, defaultId: cleanId);
      }
      throw const ApiException('No internet connection. Please check your network.');
    } on ApiException {
      rethrow;
    } catch (e) {
      if (e.toString().contains('Failed host lookup')) {
        throw const ApiException('No internet connection. Please check your network.');
      }
      throw ApiException('Network error occurred: ${e.toString()}');
    }

    // 3. Parse downloaded CIF
    try {
      return CifParser.parse(body, defaultId: cleanId);
    } catch (e) {
      throw const ApiException('Failed to parse ligand data. The file may be corrupted.');
    }
  }

  /// Clears local ligand cache if user wants to free storage
  static Future<void> clearCache() async {
    try {
      final cacheDir = await _getCacheDirectory();
      if (await cacheDir.exists()) {
        await cacheDir.delete(recursive: true);
      }
    } catch (_) {}
  }
}
