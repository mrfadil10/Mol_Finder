import 'package:flutter/material.dart';

import '../../../render/measurement_painter.dart';
import '../../../render/scene_composer.dart';
import '../viewer_controller.dart';

/// Top card in measure mode: what has been picked, the value, and the
/// measurements kept so far.
class MeasurementCard extends StatelessWidget {
  final ViewerController controller;

  const MeasurementCard({super.key, required this.controller});

  static const _hints = [
    'Tap an atom to start measuring',
    'Tap a 2nd atom for a distance',
    'Tap a 3rd atom for an angle, or keep this distance',
    'Tap a 4th atom for a torsion, or keep this angle',
    'Keep this torsion, or tap an atom to start over',
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = controller.currentMeasurement;
    return Card(
      margin: const EdgeInsets.all(12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                Expanded(
                  child: current == null
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _hints[controller.picks.length],
                              style: theme.textTheme.bodyMedium,
                            ),
                            if (controller.options.representation ==
                                Representation.cartoon)
                              Text(
                                'In Cartoon only ligand and pocket atoms can '
                                'be tapped; switch style to reach the rest.',
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                          ],
                        )
                      : Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${current.kindLabel}  ${current.valueLabel}',
                              key: const Key('measurement-value'),
                              style: theme.textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              current.atomsLabel,
                              style: theme.textTheme.bodySmall,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              _hints[controller.picks.length],
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                ),
                if (current != null)
                  TextButton.icon(
                    onPressed: controller.keepMeasurement,
                    icon: const Icon(Icons.push_pin_outlined, size: 18),
                    label: const Text('Keep'),
                  ),
                IconButton(
                  tooltip: 'Done measuring',
                  icon: const Icon(Icons.close),
                  onPressed: () => controller.setMeasuring(false),
                ),
              ],
            ),
            if (controller.pinned.isNotEmpty) ...[
              const Divider(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: [
                  for (final m in controller.pinned)
                    InputChip(
                      avatar: const CircleAvatar(
                        backgroundColor: MeasurementPainter.kept,
                        radius: 5,
                      ),
                      label: Text(m.valueLabel),
                      tooltip: '${m.kindLabel}: ${m.atomsLabel}',
                      visualDensity: VisualDensity.compact,
                      onDeleted: () => controller.removeMeasurement(m),
                    ),
                  ActionChip(
                    label: const Text('Clear all'),
                    visualDensity: VisualDensity.compact,
                    onPressed: controller.clearMeasurements,
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }
}
