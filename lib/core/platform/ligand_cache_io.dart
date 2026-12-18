import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'ligand_cache.dart';

LigandCache createLigandCache() => _FileLigandCache();

class _FileLigandCache implements LigandCache {
  Future<Directory> _directory() async {
    final base = await getApplicationDocumentsDirectory();
    return Directory('${base.path}/ligand_cache').create(recursive: true);
  }

  Future<File> _file(String id) async =>
      File('${(await _directory()).path}/$id.cif');

  @override
  Future<String?> read(String id) async {
    final file = await _file(id);
    if (!await file.exists()) return null;
    return file.readAsString();
  }

  @override
  Future<void> write(String id, String content) async {
    await (await _file(id)).writeAsString(content);
  }

  @override
  Future<void> delete(String id) async {
    final file = await _file(id);
    if (await file.exists()) await file.delete();
  }

  @override
  Future<void> clear() async {
    final dir = await _directory();
    if (await dir.exists()) await dir.delete(recursive: true);
  }
}
