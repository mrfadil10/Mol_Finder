import 'package:swifty_protein/core/constants/app_theme.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/services/api_service.dart';
import '../../core/services/pdb_search_service.dart';
import '../../core/services/structure_service.dart';
import '../../models/featured_structures.dart';
import '../../providers/auth_provider.dart';
import '../molecule_viewer/molecule_viewer.dart';
import 'pdb_search_controller.dart';

/// Full PDB entries: search the whole PDB by name, organism or ID, or
/// pick a featured one.
class StructureListView extends StatefulWidget {
  /// Injectable for tests.
  final PdbSearchController? searchController;

  const StructureListView({super.key, this.searchController});

  @override
  State<StructureListView> createState() => _StructureListViewState();
}

class _StructureListViewState extends State<StructureListView> {
  final _textController = TextEditingController();
  late final PdbSearchController _search =
      widget.searchController ?? PdbSearchController();
  String? _loadingId;

  @override
  void initState() {
    super.initState();
    _search.addListener(_onSearchChanged);
  }

  void _onSearchChanged() => setState(() {});

  @override
  void dispose() {
    _search.removeListener(_onSearchChanged);
    if (widget.searchController == null) _search.dispose();
    _textController.dispose();
    super.dispose();
  }

  /// Enter: a PDB ID opens directly; anything else searches.
  void _submit(String text) {
    if (StructureService.isValidId(text) && text.trim().length == 4) {
      _open(text);
    } else {
      _search.searchNow();
    }
  }

  Future<void> _open(String rawId) async {
    final id = rawId.trim().toUpperCase();
    if (_loadingId != null) return;
    if (!StructureService.isValidId(id)) {
      _showError('PDB IDs are 4 characters starting with a digit, like 4HHB.');
      return;
    }
    setState(() => _loadingId = id);
    try {
      final molecule = await StructureService.fetch(id);
      if (!mounted) return;
      await Navigator.of(context).push(MoleculeViewer.route(molecule));
    } on ApiException catch (e) {
      _showError(e.message);
    } catch (e) {
      _showError('Could not open $id: $e');
    } finally {
      if (mounted) setState(() => _loadingId = null);
    }
  }

  void _showError(String message) {
    if (!mounted) return;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.error_outline, color: Colors.redAccent),
            SizedBox(width: 8),
            Text('Error'),
          ],
        ),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final muted = Theme.of(context).colorScheme.onSurfaceVariant;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Structures'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Lock Session',
            onPressed: () => context.read<AuthProvider>().lockSession(),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              controller: _textController,
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search the PDB: insulin, spike, 4HHB…',
                prefixIcon: const Icon(Icons.travel_explore),
                suffixIcon: _textController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _textController.clear();
                          _search.setQuery('');
                        },
                      ),
              ),
              onChanged: _search.setQuery,
              onSubmitted: _submit,
            ),
          ),
          Expanded(
            child: _search.isActive
                ? _buildResults(muted)
                : _buildFeatured(muted),
          ),
        ],
      ),
    );
  }

  Widget _buildFeatured(Color muted) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
    children: [
      Text(
        'FEATURED',
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.8,
          color: muted,
        ),
      ),
      const SizedBox(height: 8),
      for (final s in featuredStructures)
        Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: ListTile(
            leading: _IdBadge(s.id),
            title: Text(s.name),
            subtitle: Text(s.description),
            trailing: _trailing(s.id),
            onTap: () => _open(s.id),
          ),
        ),
      const SizedBox(height: 8),
      _attribution(muted),
    ],
  );

  Widget _buildResults(Color muted) {
    if (_search.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _search.error;
    if (error != null && _search.results.isEmpty) {
      return _Message(
        icon: Icons.cloud_off,
        text: error,
        action: TextButton(
          onPressed: _search.searchNow,
          child: const Text('Try again'),
        ),
      );
    }
    if (_search.results.isEmpty) {
      return _Message(
        icon: Icons.search_off,
        text: 'No PDB entries match "${_search.query}".',
      );
    }
    final results = _search.results;
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 600) _search.loadMore();
        return false;
      },
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        itemCount: results.length + 2,
        itemBuilder: (context, i) {
          if (i == 0) {
            return Padding(
              padding: const EdgeInsets.only(bottom: 6, left: 4),
              child: Text(
                '${_formatCount(_search.totalCount)} entries',
                style: TextStyle(fontSize: 12, color: muted),
              ),
            );
          }
          if (i == results.length + 1) {
            if (_search.isLoadingMore) {
              return const Padding(
                padding: EdgeInsets.all(16),
                child: Center(child: CircularProgressIndicator()),
              );
            }
            if (_search.error != null) {
              return TextButton(
                onPressed: _search.loadMore,
                child: const Text('Could not load more. Try again'),
              );
            }
            return _attribution(muted);
          }
          return _resultTile(results[i - 1], muted);
        },
      ),
    );
  }

  Widget _resultTile(PdbEntrySummary e, Color muted) {
    final tooLarge = e.atomCount > StructureService.maxAtoms;
    final details = [
      if (e.organisms.isNotEmpty)
        e.organisms.length > 2
            ? '${e.organisms.take(2).join(', ')} +${e.organisms.length - 2}'
            : e.organisms.join(', '),
      if (e.methodLabel.isNotEmpty) e.methodLabel,
      if (e.atomCount > 0) '${_formatCount(e.atomCount)} atoms',
      if (e.releaseYear != null) '${e.releaseYear}',
    ].join('  ·  ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        enabled: !tooLarge,
        leading: _IdBadge(e.id),
        title: Text(
          e.title.isEmpty ? e.id : e.title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          tooLarge
              ? 'Too large to open here (limit '
                    '${_formatCount(StructureService.maxAtoms)} atoms)'
              : details,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        trailing: tooLarge ? null : _trailing(e.id),
        onTap: () => _open(e.id),
      ),
    );
  }

  Widget? _trailing(String id) => _loadingId == id
      ? const SizedBox(
          width: 20,
          height: 20,
          child: CircularProgressIndicator(strokeWidth: 2),
        )
      : const Icon(Icons.chevron_right);

  Widget _attribution(Color muted) => Padding(
    padding: const EdgeInsets.all(12),
    child: Text(
      'Structures from the RCSB Protein Data Bank (rcsb.org).',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 11, color: muted),
    ),
  );

  static String _formatCount(int n) {
    final s = n.toString();
    final out = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) out.write(',');
      out.write(s[i]);
    }
    return out.toString();
  }
}

class _IdBadge extends StatelessWidget {
  final String id;

  const _IdBadge(this.id);

  @override
  Widget build(BuildContext context) => CircleAvatar(
    backgroundColor: AppTheme.green.withValues(alpha: 0.18),
    child: Text(
      id,
      style: const TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.bold,
        color: AppTheme.green,
      ),
    ),
  );
}

class _Message extends StatelessWidget {
  final IconData icon;
  final String text;
  final Widget? action;

  const _Message({required this.icon, required this.text, this.action});

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 48, color: Colors.grey),
          const SizedBox(height: 12),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 15, color: Colors.grey),
          ),
          ?action,
        ],
      ),
    ),
  );
}
