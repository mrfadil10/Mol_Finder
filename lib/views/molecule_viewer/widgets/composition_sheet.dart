import 'package:flutter/material.dart';

import '../../../core/constants/cpk_colors.dart';
import '../../../models/bond.dart';
import '../../../models/composition.dart';
import '../../../models/molecule.dart';
import '../../../models/residue.dart';

/// Bottom sheet: formula, mass and what the molecule is made of.
class CompositionSheet extends StatelessWidget {
  final Molecule molecule;

  const CompositionSheet({super.key, required this.molecule});

  static Future<void> show(BuildContext context, Molecule molecule) =>
      showModalBottomSheet(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (_) => CompositionSheet(molecule: molecule),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = Composition.of(molecule);
    final isStructure = molecule.kind == MoleculeKind.structure;
    final mass = c.mass;

    String massLabel(double m) => m >= 10000
        ? '${(m / 1000).toStringAsFixed(1)} kDa'
        : '${m.toStringAsFixed(2)} g/mol';

    Widget section(String title, List<Widget> children) => Padding(
      padding: const EdgeInsets.only(top: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: theme.textTheme.titleSmall),
          const SizedBox(height: 6),
          ...children,
        ],
      ),
    );

    Widget row(String label, String value) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        children: [
          Expanded(child: Text(label)),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );

    final total = c.atomCount;
    final ssTotal = c.secondaryStructure.values.fold(0, (a, b) => a + b);

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.55,
      maxChildSize: 0.9,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(molecule.name, style: theme.textTheme.titleLarge),
          if (!isStructure || total <= 400)
            SelectableText(
              c.formula,
              key: const Key('formula'),
              style: theme.textTheme.titleMedium?.copyWith(
                fontFamily: 'monospace',
              ),
            ),
          if (mass != null)
            Text(
              (isStructure ? 'Modelled mass ' : 'Molar mass ') +
                  massLabel(mass),
              key: const Key('mass'),
              style: theme.textTheme.bodyLarge,
            ),
          if (isStructure && !c.hasHydrogens)
            Text(
              'Crystal structures rarely include hydrogens, so this mass '
              'counts the modelled heavy atoms only.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          section('Elements · $total atoms', [
            for (final e in c.elements)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 3),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 7,
                      backgroundColor: CpkColors.getColor(e.key),
                    ),
                    const SizedBox(width: 10),
                    SizedBox(
                      width: 90,
                      child: Text(CpkColors.getElementName(e.key)),
                    ),
                    Expanded(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(3),
                        child: LinearProgressIndicator(
                          value: e.value / total,
                          minHeight: 6,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 56,
                      child: Text('${e.value}', textAlign: TextAlign.end),
                    ),
                  ],
                ),
              ),
          ]),
          if (c.bondOrders.isNotEmpty)
            section('Bonds · ${molecule.bonds.length}', [
              for (final order in BondOrder.values)
                if ((c.bondOrders[order] ?? 0) > 0)
                  row(_bondLabel(order), '${c.bondOrders[order]}'),
            ]),
          if (isStructure) ...[
            section('Chains · ${c.chains.length}', [
              for (final chain in c.chains)
                row(
                  'Chain ${chain.id} · ${_kindLabel(chain.kind)}',
                  '${chain.residues.length} residues',
                ),
            ]),
            if (ssTotal > 0)
              section('Secondary structure', [
                for (final ss in SecondaryStructure.values)
                  if ((c.secondaryStructure[ss] ?? 0) > 0)
                    row(
                      _ssLabel(ss),
                      '${(100 * c.secondaryStructure[ss]! / ssTotal).round()} %',
                    ),
              ]),
            if (c.ligands.isNotEmpty || c.waterCount > 0)
              section('Other molecules', [
                for (final l in c.ligands.entries) row(l.key, '× ${l.value}'),
                if (c.waterCount > 0) row('Water', '× ${c.waterCount}'),
              ]),
          ],
        ],
      ),
    );
  }
}

String _bondLabel(BondOrder o) => switch (o) {
  BondOrder.single => 'Single',
  BondOrder.double => 'Double',
  BondOrder.triple => 'Triple',
  BondOrder.quadruple => 'Quadruple',
  BondOrder.aromatic => 'Aromatic',
  BondOrder.other => 'Other',
};

String _kindLabel(ResidueKind k) => switch (k) {
  ResidueKind.protein => 'protein',
  ResidueKind.nucleic => 'DNA/RNA',
  _ => 'other',
};

String _ssLabel(SecondaryStructure s) => switch (s) {
  SecondaryStructure.helix => 'Helix',
  SecondaryStructure.sheet => 'Strand',
  SecondaryStructure.coil => 'Coil / loop',
};
