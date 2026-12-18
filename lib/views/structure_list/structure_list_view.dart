import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/services/api_service.dart';
import '../../core/services/structure_service.dart';
import '../../models/featured_structures.dart';
import '../../providers/auth_provider.dart';
import '../molecule_viewer/molecule_viewer.dart';

/// Full PDB entries: open any by ID, or pick a featured one.
class StructureListView extends StatefulWidget {
  const StructureListView({super.key});

  @override
  State<StructureListView> createState() => _StructureListViewState();
}

class _StructureListViewState extends State<StructureListView> {
  final _idController = TextEditingController();
  String? _loadingId;

  @override
  void dispose() {
    _idController.dispose();
    super.dispose();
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
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => MoleculeViewer(molecule: molecule),
        ),
      );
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
    final muted = Theme.of(context).brightness == Brightness.dark
        ? Colors.grey.shade400
        : Colors.grey.shade600;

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
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          TextField(
            controller: _idController,
            textCapitalization: TextCapitalization.characters,
            maxLength: 4,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[A-Za-z0-9]')),
            ],
            decoration: InputDecoration(
              hintText: 'Open a PDB entry by ID (e.g. 4HHB)',
              prefixIcon: const Icon(Icons.travel_explore),
              counterText: '',
              suffixIcon: IconButton(
                icon: const Icon(Icons.arrow_forward),
                tooltip: 'Open',
                onPressed: () => _open(_idController.text),
              ),
            ),
            onSubmitted: _open,
          ),
          const SizedBox(height: 20),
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
                leading: CircleAvatar(
                  backgroundColor: const Color(0xFF00ADB5)
                      .withValues(alpha: 0.18),
                  child: Text(
                    s.id,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF00ADB5),
                    ),
                  ),
                ),
                title: Text(s.name),
                subtitle: Text(s.description),
                trailing: _loadingId == s.id
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.chevron_right),
                onTap: () => _open(s.id),
              ),
            ),
          const SizedBox(height: 8),
          Text(
            'Structures from the RCSB Protein Data Bank (rcsb.org).',
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: 11, color: muted),
          ),
        ],
      ),
    );
  }
}
