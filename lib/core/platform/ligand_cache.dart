/// Stores downloaded `.cif` files so ligands open offline: files in the app's
/// documents folder on native platforms, `localStorage` on the web.
abstract interface class LigandCache {
  Future<String?> read(String id);
  Future<void> write(String id, String content);
  Future<void> delete(String id);
  Future<void> clear();
}
