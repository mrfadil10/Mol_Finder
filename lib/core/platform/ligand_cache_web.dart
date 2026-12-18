import 'package:web/web.dart' as web;

import 'ligand_cache.dart';

LigandCache createLigandCache() => _LocalStorageLigandCache();

class _LocalStorageLigandCache implements LigandCache {
  static const _prefix = 'ligand_cache:';

  web.Storage get _storage => web.window.localStorage;

  @override
  Future<String?> read(String id) async => _storage.getItem('$_prefix$id');

  @override
  Future<void> write(String id, String content) async {
    try {
      _storage.setItem('$_prefix$id', content);
    } catch (_) {
      // Quota exceeded (about 5 MB): the cache is optional, so skip it.
    }
  }

  @override
  Future<void> delete(String id) async => _storage.removeItem('$_prefix$id');

  @override
  Future<void> clear() async {
    final keys = [
      for (var i = 0; i < _storage.length; i++)
        if (_storage.key(i) case final key? when key.startsWith(_prefix)) key,
    ];
    for (final key in keys) {
      _storage.removeItem(key);
    }
  }
}
