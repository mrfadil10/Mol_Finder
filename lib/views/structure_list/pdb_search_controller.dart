import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../core/services/api_service.dart';
import '../../core/services/pdb_search_service.dart';

/// Search-as-you-type over the PDB, one page at a time.
class PdbSearchController extends ChangeNotifier {
  static const debounce = Duration(milliseconds: 350);
  static const pageSize = 25;

  final PdbSearchService _service;
  Timer? _timer;
  // Each query gets a number; responses for older queries are dropped,
  // so a slow reply never overwrites newer results.
  int _generation = 0;

  String query = '';
  List<PdbEntrySummary> results = [];
  int totalCount = 0;
  bool isLoading = false;
  bool isLoadingMore = false;
  String? error;

  PdbSearchController({PdbSearchService? service})
    : _service = service ?? PdbSearchService();

  bool get isActive => query.isNotEmpty;
  bool get hasMore => results.length < totalCount;

  void setQuery(String text) {
    final q = text.trim();
    if (q == query) return;
    query = q;
    _timer?.cancel();
    _generation++;
    error = null;
    if (q.isEmpty) {
      results = [];
      totalCount = 0;
      isLoading = false;
      notifyListeners();
      return;
    }
    isLoading = true;
    notifyListeners();
    _timer = Timer(debounce, () => _run(_generation));
  }

  /// Runs the current query now (search button, retry).
  void searchNow() {
    if (query.isEmpty) return;
    _timer?.cancel();
    _generation++;
    isLoading = true;
    error = null;
    notifyListeners();
    _run(_generation);
  }

  Future<void> _run(int generation) async {
    try {
      final page = await _service.search(query, rows: pageSize);
      if (generation != _generation) return;
      results = page.entries;
      totalCount = page.totalCount;
    } on ApiException catch (e) {
      if (generation != _generation) return;
      error = e.message;
      results = [];
      totalCount = 0;
    } finally {
      if (generation == _generation) {
        isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (isLoading || isLoadingMore || !hasMore || error != null) return;
    final generation = _generation;
    isLoadingMore = true;
    notifyListeners();
    try {
      final page = await _service.search(
        query,
        start: results.length,
        rows: pageSize,
      );
      if (generation != _generation) return;
      final seen = {for (final r in results) r.id};
      results = [...results, ...page.entries.where((e) => seen.add(e.id))];
      totalCount = page.totalCount;
    } on ApiException catch (e) {
      if (generation == _generation) error = e.message;
    } finally {
      if (generation == _generation) {
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }
}
