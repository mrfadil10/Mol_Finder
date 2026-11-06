import 'package:flutter/material.dart';
import '../../../models/atom.dart';

class AtomInfoCard extends StatelessWidget {
  final Atom atom;
  final VoidCallback onDismiss;

  const AtomInfoCard({
    super.key,
    required this.atom,
    required this.onDismiss,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return Card(
      elevation: 6,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: atom.cpkColor.withValues(alpha: 0.6),
            width: 2,
          ),
        ),
        child: Row(
          children: [
            // Element CPK colored badge
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: atom.cpkColor,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70, width: 1.5),
              ),
              child: Center(
                child: Text(
                  atom.symbol,
                  style: TextStyle(
                    color: atom.symbol == 'H' || atom.symbol == 'S' || atom.symbol == 'P'
                        ? Colors.black87
                        : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            // Mandatory info: Element symbol (at minimum), atom id, coordinates
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Text(
                        'Element: ${atom.symbol} (${atom.elementName})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Atom ID: ${atom.id}',
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark ? Colors.grey.shade300 : Colors.grey.shade700,
                    ),
                  ),
                  Text(
                    'Coords: (${atom.x.toStringAsFixed(2)}, ${atom.y.toStringAsFixed(2)}, ${atom.z.toStringAsFixed(2)}) Å',
                    style: TextStyle(
                      fontSize: 12,
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.close, size: 20),
              tooltip: 'Dismiss',
              onPressed: onDismiss,
            ),
          ],
        ),
      ),
    );
  }
}
