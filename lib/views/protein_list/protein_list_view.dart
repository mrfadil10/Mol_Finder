import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/protein_list_provider.dart';
import '../protein_view/protein_view.dart';
import 'widgets/protein_tile.dart';

class ProteinListView extends StatefulWidget {
  const ProteinListView({super.key});

  @override
  State<ProteinListView> createState() => _ProteinListViewState();
}

class _ProteinListViewState extends State<ProteinListView> {
  final TextEditingController _searchController = TextEditingController();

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
    final listProvider = context.watch<ProteinListProvider>();
    final authProvider = context.read<AuthProvider>();
    final displayList = listProvider.filteredLigands;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Swifty Protein'),
        actions: [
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
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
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

          // Count info header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Ligands: ${displayList.length} of ${listProvider.allLigands.length}',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Theme.of(context).brightness == Brightness.dark
                        ? Colors.grey.shade400
                        : Colors.grey.shade600,
                  ),
                ),
                if (listProvider.isLoadingMolecule)
                  Row(
                    children: [
                      const SizedBox(
                        width: 12,
                        height: 12,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        'Fetching ${listProvider.loadingLigandId}...',
                        style: const TextStyle(fontSize: 12, color: Color(0xFF00ADB5)),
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
                            const Icon(
                              Icons.search_off,
                              size: 48,
                              color: Colors.grey,
                            ),
                            const SizedBox(height: 12),
                            Text(
                              'No ligands matching "${_searchController.text}".',
                              style: const TextStyle(fontSize: 15, color: Colors.grey),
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
