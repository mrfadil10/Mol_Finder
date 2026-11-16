import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/protein_list_provider.dart';
import '../protein_view/protein_view.dart';
import '../settings/settings_view.dart';
import 'widgets/protein_tile.dart';

class ProteinListView extends StatefulWidget {
  final String? username;

  const ProteinListView({super.key, this.username});

  @override
  State<ProteinListView> createState() => _ProteinListViewState();
}

class _ProteinListViewState extends State<ProteinListView> {
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ProteinListProvider>().loadFavoritesForUser(widget.username);
    });
  }

  @override
  void didUpdateWidget(covariant ProteinListView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.username != widget.username) {
      context.read<ProteinListProvider>().loadFavoritesForUser(widget.username);
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _handleSelectLigand(
    ProteinListProvider provider,
    String ligandId,
  ) async {
    final molecule = await provider.loadMolecule(ligandId);

    if (!mounted) return;

    if (molecule != null) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ProteinView(molecule: molecule),
        ),
      );
    } else {
      final errorMsg = provider.errorMessage ?? 'Failed to load ligand data.';
      showDialog(
        context: context,
        barrierColor: const Color(0xFF060907).withValues(alpha: 0.82),
        builder: (ctx) => SwiftyErrorDialog(
          eyebrow: 'LIGAND FETCH ERROR',
          title: 'Could not load ligand',
          message: errorMsg,
          primaryButtonLabel: 'Try again',
          onPrimaryPressed: () {
            provider.clearError();
            Navigator.pop(ctx);
            _handleSelectLigand(provider, ligandId);
          },
          secondaryButtonLabel: 'Dismiss',
          onSecondaryPressed: () {
            provider.clearError();
            Navigator.pop(ctx);
          },
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final listProvider = context.watch<ProteinListProvider>();
    final authProvider = context.read<AuthProvider>();
    final displayList = listProvider.filteredLigands;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Swifty Protein'),
            Text(
              'Your molecular library',
              style: TextStyle(
                fontSize: 12,
                color: isDark ? AppTheme.textSecondary : Colors.grey.shade600,
                fontWeight: FontWeight.normal,
              ),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined),
            tooltip: 'Settings',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsView()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.lock_outline),
            tooltip: 'Lock Session',
            onPressed: () {
              authProvider.lockSession();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Real-time Search Bar (Mandatory VI.3)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search ligand by ID (e.g. 001, HEM, ATP)...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          listProvider.setSearchQuery('');
                        },
                      )
                    : null,
              ),
              onChanged: (val) {
                listProvider.setSearchQuery(val);
              },
            ),
          ),

          // Filter chips: All vs Favorites (Bonus VII.5)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Row(
              children: [
                FilterChip(
                  label: Text('All (${listProvider.allLigands.length})'),
                  selected: !listProvider.showOnlyFavorites,
                  onSelected: (_) => listProvider.setShowOnlyFavorites(false),
                  backgroundColor: AppTheme.surfaceDark,
                  selectedColor: AppTheme.primaryLavender.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: !listProvider.showOnlyFavorites
                        ? AppTheme.primaryLavender
                        : AppTheme.borderDark,
                  ),
                ),
                const SizedBox(width: 8),
                FilterChip(
                  avatar: Icon(
                    Icons.star_rounded,
                    size: 16,
                    color: listProvider.showOnlyFavorites
                        ? const Color(0xFFFFD123)
                        : AppTheme.textSecondary,
                  ),
                  label: Text('Favorites (${listProvider.favorites.length})'),
                  selected: listProvider.showOnlyFavorites,
                  onSelected: (_) => listProvider.setShowOnlyFavorites(true),
                  backgroundColor: AppTheme.surfaceDark,
                  selectedColor: const Color(0xFFFFD123).withValues(alpha: 0.2),
                  side: BorderSide(
                    color: listProvider.showOnlyFavorites
                        ? const Color(0xFFFFD123)
                        : AppTheme.borderDark,
                  ),
                ),
                const Spacer(),
                if (listProvider.isLoadingMolecule)
                  Row(
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppTheme.primaryLavender,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        listProvider.loadingLigandId ?? '',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.primaryLavender,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),

          // Ligands List View (Mandatory VI.3)
          Expanded(
            child: listProvider.isLoadingList
                ? const Center(child: CircularProgressIndicator())
                : displayList.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              listProvider.showOnlyFavorites
                                  ? Icons.star_border_rounded
                                  : Icons.search_off,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              listProvider.showOnlyFavorites
                                  ? 'No favorite ligands yet.\nTap the star icon on any ligand to bookmark it!'
                                  : 'No ligands matching "${_searchController.text}".',
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 14, color: Colors.grey),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: displayList.length,
                        physics: const BouncingScrollPhysics(),
                        itemBuilder: (context, index) {
                          final ligandId = displayList[index];
                          final isItemLoading =
                              listProvider.isLoadingMolecule &&
                              listProvider.loadingLigandId == ligandId;

                          return ProteinTile(
                            ligandId: ligandId,
                            isLoading: isItemLoading,
                            isFavorite: listProvider.isFavorite(ligandId),
                            onToggleFavorite: () =>
                                listProvider.toggleFavorite(ligandId),
                            onTap: () => _handleSelectLigand(
                              listProvider,
                              ligandId,
                            ),
                          );
                        },
                      ),
          ),
        ],
      ),
    );
  }
}
