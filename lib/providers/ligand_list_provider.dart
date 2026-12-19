import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:shared_preferences/shared_preferences.dart';

import '../core/services/api_service.dart';
import '../models/ligand_entry.dart';
import '../models/molecule.dart';

enum LigandFilter { all, favorites, recent }

/// The ligand catalog with search, favorites and recently viewed.
/// Favorites and recents are kept on this device.
class LigandListProvider extends ChangeNotifier {
  static const catalogAsset = 'assets/ligand_catalog.json';
  static const favoritesKey = 'ligand_favorites';
  static const recentsKey = 'ligand_recents';
  static const maxRecents = 20;

  List<LigandEntry> _all = [];
  Map<String, LigandEntry> _byId = {};
  List<LigandEntry> _visible = [];
  String _query = '';
  LigandFilter _filter = LigandFilter.all;
  Set<String> _favorites = {};
  List<String> _recents = [];

  bool _isLoadingList = true;
  String? _loadingLigandId;
  String? _errorMessage;

  List<LigandEntry> get all => _all;
  List<LigandEntry> get visible => _visible;
  String get searchQuery => _query;
  LigandFilter get filter => _filter;
  Set<String> get favorites => _favorites;
  List<String> get recents => _recents;
  bool get isLoadingList => _isLoadingList;
  bool get isLoadingMolecule => _loadingLigandId != null;
  String? get loadingLigandId => _loadingLigandId;
  String? get errorMessage => _errorMessage;

  LigandEntry? operator [](String id) => _byId[id];
  bool isFavorite(String id) => _favorites.contains(id);

  /// Loads the bundled catalog, or [catalogJson] in tests.
  LigandListProvider({String? catalogJson}) {
    ready = _load(catalogJson);
  }

  /// Completes once the catalog and saved favorites are loaded.
  late final Future<void> ready;

  Future<void> _load(String? catalogJson) async {
    try {
      final raw = catalogJson ?? await rootBundle.loadString(catalogAsset);
      _all = await compute(_parseCatalog, raw);
      _byId = {for (final e in _all) e.id: e};
    } catch (e) {
      debugPrint('Could not load the ligand catalog: $e');
    }
    try {
      final prefs = await SharedPreferences.getInstance();
      _favorites = (prefs.getStringList(favoritesKey) ?? const []).toSet();
      _recents = prefs.getStringList(recentsKey) ?? [];
    } catch (e) {
      // The list still works without saved favorites.
      debugPrint('Could not read saved favorites: $e');
    } finally {
      _isLoadingList = false;
      _update();
    }
  }

  static List<LigandEntry> _parseCatalog(String raw) => [
    for (final item in jsonDecode(raw) as List)
      LigandEntry.fromJson(item as Map<String, dynamic>),
  ];

  void setSearchQuery(String query) {
    _query = query.trim().toLowerCase();
    _update();
  }

  void setFilter(LigandFilter filter) {
    _filter = filter;
    _update();
  }

  void _update() {
    final source = switch (_filter) {
      LigandFilter.all => _all,
      LigandFilter.favorites => _all.where((e) => _favorites.contains(e.id)),
      // Most recent first.
      LigandFilter.recent => [for (final id in _recents) ?_byId[id]],
    };
    if (_query.isEmpty) {
      _visible = source.toList();
    } else {
      final ranked = <(int, int, LigandEntry)>[];
      var order = 0;
      for (final e in source) {
        final rank = e.matchRank(_query);
        if (rank != null) ranked.add((rank, order++, e));
      }
      ranked.sort(
        (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
      );
      _visible = [for (final r in ranked) r.$3];
    }
    notifyListeners();
  }

  Future<void> toggleFavorite(String id) async {
    if (!_favorites.remove(id)) _favorites.add(id);
    _update();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(favoritesKey, _favorites.toList()..sort());
  }

  Future<void> _addRecent(String id) async {
    _recents
      ..remove(id)
      ..insert(0, id);
    if (_recents.length > maxRecents) {
      _recents.removeRange(maxRecents, _recents.length);
    }
    _update();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(recentsKey, _recents);
  }

  Future<void> clearRecents() async {
    _recents.clear();
    _update();
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(recentsKey);
  }

  /// Fetches the ligand's 3D model from RCSB (or the cache) and records
  /// it as recently viewed.
  Future<Molecule?> loadMolecule(
    String ligandId, {
    Future<Molecule> Function(String id) fetch = ApiService.fetchMolecule,
  }) async {
    _loadingLigandId = ligandId;
    _errorMessage = null;
    notifyListeners();
    try {
      final molecule = await fetch(ligandId);
      await _addRecent(ligandId);
      return molecule;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred: $e';
      return null;
    } finally {
      _loadingLigandId = null;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
