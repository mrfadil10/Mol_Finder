import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/navigation/deep_link.dart';
import '../core/services/api_service.dart';
import '../core/services/structure_service.dart';
import '../models/molecule.dart';
import '../providers/ligand_list_provider.dart';
import 'molecule_viewer/molecule_viewer.dart';

/// Opens a shared link: downloads the entry or ligand, then shows it the
/// way the link describes.
class DeepLinkPage extends StatefulWidget {
  final DeepLink link;

  /// Injectable for tests.
  final Future<Molecule> Function(DeepLink link)? load;

  const DeepLinkPage({super.key, required this.link, this.load});

  /// Replaces the network in tests.
  @visibleForTesting
  static Future<Molecule> Function(DeepLink link)? debugLoad;

  static Route<void> route(DeepLink link) => MaterialPageRoute<void>(
    settings: RouteSettings(name: link.path),
    builder: (_) => DeepLinkPage(link: link),
  );

  @override
  State<DeepLinkPage> createState() => _DeepLinkPageState();
}

class _DeepLinkPageState extends State<DeepLinkPage> {
  late Future<Molecule> _molecule = _load();

  Future<Molecule> _load() {
    final custom = widget.load ?? DeepLinkPage.debugLoad;
    if (custom != null) return custom(widget.link);
    final link = widget.link;
    if (link.kind == DeepLinkKind.structure) {
      return StructureService.fetch(link.id);
    }
    // Through the list provider, so it shows up under Recent.
    final ligands = context.read<LigandListProvider?>();
    if (ligands == null) return ApiService.fetchMolecule(link.id);
    return ligands.loadMolecule(link.id).then((m) {
      if (m == null) {
        throw ApiException(
          ligands.errorMessage ?? 'Could not load ${link.id}.',
        );
      }
      return m;
    });
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<Molecule>(
      future: _molecule,
      builder: (context, snapshot) {
        final molecule = snapshot.data;
        if (molecule != null) {
          return MoleculeViewer(
            molecule: molecule,
            initialOptions: widget.link.optionsFor(molecule),
          );
        }
        final error = snapshot.error;
        return Scaffold(
          appBar: AppBar(title: Text(widget.link.id)),
          body: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: error == null
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const CircularProgressIndicator(),
                        const SizedBox(height: 16),
                        Text('Opening ${widget.link.id}…'),
                      ],
                    )
                  : Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 48,
                          color: Colors.redAccent,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          error is ApiException
                              ? error.message
                              : 'Could not open ${widget.link.id}.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        TextButton(
                          onPressed: () => setState(() => _molecule = _load()),
                          child: const Text('Try again'),
                        ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
