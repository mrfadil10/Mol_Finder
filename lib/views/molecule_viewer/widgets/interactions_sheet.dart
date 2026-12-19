import 'package:flutter/material.dart';

import '../../../models/interaction.dart';
import '../../../models/residue.dart';
import '../../../render/interaction_painter.dart';

/// Lists the focused ligand's interactions, grouped by type.
class InteractionsSheet extends StatelessWidget {
  final Residue ligand;
  final List<Interaction> interactions;

  const InteractionsSheet({
    super.key,
    required this.ligand,
    required this.interactions,
  });

  static Future<void> show(
    BuildContext context,
    Residue ligand,
    List<Interaction> interactions,
  ) => showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) =>
        InteractionsSheet(ligand: ligand, interactions: interactions),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.5,
      maxChildSize: 0.9,
      builder: (context, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
        children: [
          Text(
            '${ligand.name} ${ligand.chainId}${ligand.number} · interactions',
            style: theme.textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'Found from heavy-atom geometry: crystal structures rarely '
            'include hydrogens, so hydrogen bonds are polar contacts of '
            'hydrogen-bond length (2.5–3.5 Å).',
            style: theme.textTheme.bodySmall?.copyWith(color: muted),
          ),
          if (interactions.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 24),
              child: Text('No interactions found.'),
            ),
          for (final type in InteractionType.values)
            if (interactions.any((i) => i.type == type)) ...[
              const SizedBox(height: 16),
              Row(
                children: [
                  CircleAvatar(
                    radius: 6,
                    backgroundColor: InteractionPainter.colors[type],
                  ),
                  const SizedBox(width: 8),
                  Text(type.label, style: theme.textTheme.titleSmall),
                ],
              ),
              const SizedBox(height: 4),
              for (final i in interactions.where((i) => i.type == type))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '${i.ligandLabel}  →  ${i.partnerLabel}'
                          '${i.detail.isEmpty ? '' : '  (${i.detail})'}',
                        ),
                      ),
                      Text(
                        '${i.distance.toStringAsFixed(2)} Å',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                  ),
                ),
            ],
        ],
      ),
    );
  }
}
