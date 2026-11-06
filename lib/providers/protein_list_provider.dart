import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;
import '../../models/molecule.dart';
import '../core/services/api_service.dart';

class ProteinListProvider extends ChangeNotifier {
  List<String> _allLigands = [];
  List<String> _filteredLigands = [];
  String _searchQuery = '';
  bool _isLoadingList = true;
  bool _isLoadingMolecule = false;
  String? _loadingLigandId;
  String? _errorMessage;

  List<String> get allLigands => _allLigands;
  List<String> get filteredLigands => _filteredLigands;
  String get searchQuery => _searchQuery;
  bool get isLoadingList => _isLoadingList;
  bool get isLoadingMolecule => _isLoadingMolecule;
  String? get loadingLigandId => _loadingLigandId;
  String? get errorMessage => _errorMessage;

  ProteinListProvider() {
    _loadLigandsList();
  }

  Future<void> _loadLigandsList() async {
    try {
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

  void setSearchQuery(String query) {
    _searchQuery = query.trim().toUpperCase();
    _filter();
    notifyListeners();
  }

  void _filter() {
    if (_searchQuery.isEmpty) {
      _filteredLigands = List.from(_allLigands);
    } else {
      _filteredLigands = _allLigands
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
