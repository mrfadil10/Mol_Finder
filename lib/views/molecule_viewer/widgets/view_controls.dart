import 'package:flutter/material.dart';

import '../../../models/interaction.dart';
import '../../../models/molecule.dart';
import '../../../models/residue.dart';
import '../../../render/interaction_painter.dart';
import '../../../render/scene_composer.dart';
import '../viewer_controller.dart';
import 'interactions_sheet.dart';

/// Bottom panel: display style, colors, water, and the bound ligands to
/// zoom in on.
class ViewControls extends StatelessWidget {
  final ViewerController controller;
  final ValueChanged<Residue?> onFocusLigand;

  const ViewControls({
    super.key,
    required this.controller,
    required this.onFocusLigand,
  });

  static bool _isStructure(Molecule m) => m.kind == MoleculeKind.structure;
  static bool _hasHydrogens(Molecule m) => m.atoms.any((a) => a.isHydrogen);

  /// Room the panel takes, so overlays can sit above it.
  static double estimatedHeight(Molecule m, {bool focused = false}) {
    if (!_isStructure(m)) return _hasHydrogens(m) ? 108 : 64;
    return m.ligands.isEmpty ? 112 : (focused ? 200 : 156);
  }

  @override
  Widget build(BuildContext context) {
    final molecule = controller.molecule;
    final options = controller.options;
    final reps = ViewOptions.representationsFor(molecule);
    final ligands = _distinctLigands(molecule);
    final accent = Theme.of(context).colorScheme.primary;

    return Material(
      color: Theme.of(context).scaffoldBackgroundColor.withValues(alpha: 0.88),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SegmentedButton<Representation>(
                showSelectedIcon: false,
                segments: [
                  for (final r in reps)
                    ButtonSegment(value: r, label: Text(r.label)),
                ],
                selected: {options.representation},
                onSelectionChanged: (s) => controller.options = options
                    .copyWith(representation: s.first),
              ),
              if (!_isStructure(molecule) && _hasHydrogens(molecule)) ...[
                const SizedBox(height: 6),
                Row(children: [_hydrogenChip(options)]),
              ],
              if (_isStructure(molecule)) ...[
                const SizedBox(height: 6),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      const Text('Color', style: TextStyle(fontSize: 12)),
                      const SizedBox(width: 8),
                      for (final mode in ColorMode.values) ...[
                        ChoiceChip(
                          label: Text(mode.label),
                          visualDensity: VisualDensity.compact,
                          selected: options.colorMode == mode,
                          onSelected: (_) => controller.options = options
                              .copyWith(colorMode: mode),
                        ),
                        const SizedBox(width: 6),
                      ],
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('Water'),
                        visualDensity: VisualDensity.compact,
                        selected: options.showWater,
                        onSelected: (v) =>
                            controller.options = options.copyWith(showWater: v),
                      ),
                      if (_hasHydrogens(molecule)) ...[
                        const SizedBox(width: 6),
                        _hydrogenChip(options),
                      ],
                    ],
                  ),
                ),
              ],
              if (ligands.isNotEmpty) ...[
                const SizedBox(height: 6),
                SizedBox(
                  height: 36,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: Center(
                          child: Text(
                            'Ligands',
                            style: TextStyle(fontSize: 12, color: accent),
                          ),
                        ),
                      ),
                      for (final l in ligands)
                        Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            avatar: const Icon(Icons.my_location, size: 16),
                            label: Text('${l.name} ${l.chainId}${l.number}'),
                            visualDensity: VisualDensity.compact,
                            selected: identical(options.focusLigand, l),
                            onSelected: (selected) =>
                                onFocusLigand(selected ? l : null),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
              if (options.focusLigand case final ligand?) ...[
                const SizedBox(height: 6),
                _interactionsRow(context, ligand),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _interactionsRow(BuildContext context, Residue ligand) {
    final found = controller.interactions;
    return SizedBox(
      height: 36,
      child: ListView(
        scrollDirection: Axis.horizontal,
        children: [
          FilterChip(
            label: Text(
              found.isEmpty
                  ? 'No interactions'
                  : '${found.length} interactions',
            ),
            visualDensity: VisualDensity.compact,
            selected: controller.showInteractions && found.isNotEmpty,
            onSelected: found.isEmpty
                ? null
                : (v) => controller.interactionsVisible = v,
          ),
          for (final type in InteractionType.values)
            if (found.any((i) => i.type == type))
              Padding(
                padding: const EdgeInsets.only(left: 6),
                child: ActionChip(
                  avatar: CircleAvatar(
                    backgroundColor: InteractionPainter.colors[type],
                    radius: 6,
                  ),
                  label: Text(
                    '${found.where((i) => i.type == type).length} '
                    '${type.shortLabel}',
                  ),
                  visualDensity: VisualDensity.compact,
                  onPressed: () =>
                      InteractionsSheet.show(context, ligand, found),
                ),
              ),
        ],
      ),
    );
  }

  Widget _hydrogenChip(ViewOptions options) => FilterChip(
    label: const Text('Hydrogens'),
    visualDensity: VisualDensity.compact,
    selected: options.showHydrogens,
    onSelected: (v) => controller.options = options.copyWith(showHydrogens: v),
  );

  /// Ligands worth focusing on: drug-like molecules first, then
  /// single-atom ions, skipping very common crystallization additives.
  static List<Residue> _distinctLigands(Molecule m) {
    const additives = {
      'SO4', 'PO4', 'GOL', 'EDO', 'ACT', 'PEG', 'DMS', 'CL', 'NA', 'K', //
      'IOD', 'BR', 'FMT', 'ACY', 'TRS', 'MPD', 'PG4', 'NO3', 'SCN', 'IMD',
    };
    final ligands = m.ligands.where((l) => !additives.contains(l.name)).toList()
      ..sort((a, b) => b.atoms.length.compareTo(a.atoms.length));
    return ligands.take(24).toList();
  }
}
