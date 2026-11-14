import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../models/molecule.dart';
import '../core/services/api_service.dart';
import '../core/services/preferences_service.dart';

class ProteinListProvider extends ChangeNotifier {
  List<String> _allLigands = [];
  List<String> _filteredLigands = [];
  Set<String> _favorites = {};
  bool _showOnlyFavorites = false;
  String _searchQuery = '';
  bool _isLoadingList = true;
  bool _isLoadingMolecule = false;
  String? _loadingLigandId;
  String? _errorMessage;
  String? _activeUsername;

  List<String> get allLigands => _allLigands;
  List<String> get filteredLigands => _filteredLigands;
  Set<String> get favorites => _favorites;
  bool get showOnlyFavorites => _showOnlyFavorites;
  String get searchQuery => _searchQuery;
  bool get isLoadingList => _isLoadingList;
  bool get isLoadingMolecule => _isLoadingMolecule;
  String? get loadingLigandId => _loadingLigandId;
  String? get errorMessage => _errorMessage;
  String? get activeUsername => _activeUsername;

  ProteinListProvider() {
    _loadLigandsList();
  }

  Future<void> _loadLigandsList() async {
    try {
      _favorites = await PreferencesService.getFavorites(username: _activeUsername);
      final raw = await rootBundle.loadString('assets/ligands.txt');
      final lines = raw.split('\n');
      _allLigands = lines
          .map((s) => s.trim().toUpperCase())
          .where((s) => s.isNotEmpty)
          .toSet() // deduplicate if any
          .toList();
      _filter();
    } catch (e) {
      debugPrint('Error loading ligands asset: $e');
      _allLigands = [];
      _filteredLigands = [];
    } finally {
      _isLoadingList = false;
      notifyListeners();
    }
  }

  /// Sets the active user and reloads their specific favorites list
  Future<void> loadFavoritesForUser(String? username) async {
    final clean = username?.trim().toLowerCase();
    _activeUsername = clean;
    _favorites = await PreferencesService.getFavorites(username: _activeUsername);
    _filter();
    notifyListeners();
  }

  void clearUser() {
    _activeUsername = null;
    _favorites = {};
    _filter();
    notifyListeners();
  }

  bool isFavorite(String id) => _favorites.contains(id.trim().toUpperCase());

  Future<void> toggleFavorite(String id) async {
    final clean = id.trim().toUpperCase();
    final isFav = await PreferencesService.toggleFavorite(clean, username: _activeUsername);
    if (isFav) {
      _favorites.add(clean);
    } else {
      _favorites.remove(clean);
    }
    _filter();
    notifyListeners();
  }

  void setShowOnlyFavorites(bool val) {
    if (_showOnlyFavorites == val) return;
    _showOnlyFavorites = val;
    _filter();
    notifyListeners();
  }

  void setSearchQuery(String query) {
    _searchQuery = query.trim().toUpperCase();
    _filter();
    notifyListeners();
  }

  void _filter() {
    Iterable<String> source = _allLigands;
    if (_showOnlyFavorites) {
      source = source.where((item) => _favorites.contains(item));
    }
    if (_searchQuery.isEmpty) {
      _filteredLigands = source.toList();
    } else {
      _filteredLigands = source
          .where((item) => item.contains(_searchQuery))
          .toList();
    }
  }

  /// Fetches molecule from RCSB / cache with loading indication
  Future<Molecule?> loadMolecule(String ligandId) async {
    _isLoadingMolecule = true;
    _loadingLigandId = ligandId;
    _errorMessage = null;
    notifyListeners();

    try {
      final mol = await ApiService.fetchMolecule(ligandId);
      return mol;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      return null;
    } catch (e) {
      _errorMessage = 'An unexpected error occurred: ${e.toString()}';
      return null;
    } finally {
      _isLoadingMolecule = false;
      _loadingLigandId = null;
      notifyListeners();
    }
  }

  void clearError() {
    _errorMessage = null;
    notifyListeners();
  }
}
