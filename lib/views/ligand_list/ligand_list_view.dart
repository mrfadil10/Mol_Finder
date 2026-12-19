import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../providers/auth_provider.dart';
import '../../providers/ligand_list_provider.dart';
import '../molecule_viewer/molecule_viewer.dart';
import 'widgets/ligand_tile.dart';

class LigandListView extends StatefulWidget {
  const LigandListView({super.key});

  @override
  State<LigandListView> createState() => _LigandListViewState();
}

class _LigandListViewState extends State<LigandListView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleSelectLigand(
    LigandListProvider provider,
    String ligandId,
  ) async {
    final molecule = await provider.loadMolecule(ligandId);

    if (!mounted) return;

    if (molecule != null) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => MoleculeViewer(molecule: molecule)),
      );
    } else {
      final errorMsg = provider.errorMessage ?? 'Failed to load ligand data.';
      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Row(
            children: [
              Icon(Icons.error_outline, color: Colors.redAccent),
              SizedBox(width: 8),
              Text('Error'),
            ],
          ),
          content: Text(errorMsg),
          actions: [
            TextButton(
              onPressed: () {
                provider.clearError();
                Navigator.pop(ctx);
              },
              child: const Text('OK'),
            ),
          ],
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LigandListProvider>();
    final authProvider = context.read<AuthProvider>();
    final theme = Theme.of(context);
    final visible = provider.visible;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Mol Finder'),
        actions: [
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Lock Session',
            onPressed: authProvider.lockSession,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search by ID, name or formula',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        tooltip: 'Clear search',
                        onPressed: () {
                          _searchController.clear();
                          provider.setSearchQuery('');
                        },
                      )
                    : null,
              ),
              onChanged: provider.setSearchQuery,
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                for (final (filter, label) in [
                  (LigandFilter.all, 'All'),
                  (
                    LigandFilter.favorites,
                    'Favorites (${provider.favorites.length})',
                  ),
                  (LigandFilter.recent, 'Recent (${provider.recents.length})'),
                ])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(label),
                      selected: provider.filter == filter,
                      onSelected: (_) => provider.setFilter(filter),
                    ),
                  ),
                if (provider.filter == LigandFilter.recent &&
                    provider.recents.isNotEmpty)
                  TextButton(
                    onPressed: provider.clearRecents,
                    child: const Text('Clear'),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
            child: Row(
              children: [
                Text(
                  '${visible.length} of ${provider.all.length} ligands',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                if (provider.isLoadingMolecule)
                  Text(
                    'Fetching ${provider.loadingLigandId}…',
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: theme.colorScheme.primary,
                    ),
                  ),
              ],
            ),
          ),
          Expanded(
            child: provider.isLoadingList
                ? const Center(child: CircularProgressIndicator())
                : visible.isEmpty
                ? _EmptyState(
                    filter: provider.filter,
                    query: _searchController.text,
                  )
                : ListView.builder(
                    itemCount: visible.length,
                    padding: const EdgeInsets.only(bottom: 12),
                    itemBuilder: (context, index) {
                      final entry = visible[index];
                      return LigandTile(
                        key: ValueKey(entry.id),
                        entry: entry,
                        isLoading: provider.loadingLigandId == entry.id,
                        isFavorite: provider.isFavorite(entry.id),
                        onTap: () => _handleSelectLigand(provider, entry.id),
                        onToggleFavorite: () =>
                            provider.toggleFavorite(entry.id),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final LigandFilter filter;
  final String query;

  const _EmptyState({required this.filter, required this.query});

  @override
  Widget build(BuildContext context) {
    final (icon, message) = query.isNotEmpty
        ? (Icons.search_off, 'No ligands match "$query".')
        : switch (filter) {
            LigandFilter.favorites => (
              Icons.star_border_rounded,
              'Tap the star on a ligand to keep it here.',
            ),
            LigandFilter.recent => (
              Icons.history,
              'Ligands you open will show up here.',
            ),
            LigandFilter.all => (Icons.error_outline, 'No ligands loaded.'),
          };
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48, color: Colors.grey),
            const SizedBox(height: 12),
            Text(
              message,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 15, color: Colors.grey),
            ),
          ],
        ),
      ),
    );
  }
}
