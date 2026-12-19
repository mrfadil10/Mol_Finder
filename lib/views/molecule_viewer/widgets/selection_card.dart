import 'package:swifty_protein/core/constants/app_theme.dart';
import 'package:flutter/material.dart';

import '../../../models/atom.dart';
import '../../../models/residue.dart';

/// Details of what the user tapped: an atom (element, name, coordinates,
/// and its residue in a full entry) or, on a cartoon, a residue.
class SelectionCard extends StatelessWidget {
  final Atom? atom;
  final Residue? residue;
  final VoidCallback onDismiss;

  const SelectionCard({
    super.key,
    this.atom,
    this.residue,
    required this.onDismiss,
  });

  static const _residueNames = {
    'ALA': 'Alanine', 'ARG': 'Arginine', 'ASN': 'Asparagine', //
    'ASP': 'Aspartate', 'CYS': 'Cysteine', 'GLN': 'Glutamine',
    'GLU': 'Glutamate', 'GLY': 'Glycine', 'HIS': 'Histidine',
    'ILE': 'Isoleucine', 'LEU': 'Leucine', 'LYS': 'Lysine',
    'MET': 'Methionine', 'PHE': 'Phenylalanine', 'PRO': 'Proline',
    'SER': 'Serine', 'THR': 'Threonine', 'TRP': 'Tryptophan',
    'TYR': 'Tyrosine', 'VAL': 'Valine', 'HOH': 'Water',
    'DA': 'Deoxyadenosine', 'DC': 'Deoxycytidine', 'DG': 'Deoxyguanosine',
    'DT': 'Deoxythymidine', 'A': 'Adenosine', 'C': 'Cytidine',
    'G': 'Guanosine', 'U': 'Uridine',
  };

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final muted = isDark ? Colors.grey.shade400 : Colors.grey.shade600;
    final r = residue ?? atom?.residue;
    final accent = atom?.cpkColor ?? AppTheme.yellow;
    final badge = atom?.symbol ?? r?.name ?? '?';

    final lines = <String>[];
    final String title;
    if (atom != null) {
      final a = atom!;
      title = 'Element: ${a.symbol} (${a.elementName})';
      lines.add('Atom: ${a.id}');
      if (r != null) lines.add(_residueLine(r));
      lines.add(
        'Coords: (${a.x.toStringAsFixed(2)}, ${a.y.toStringAsFixed(2)}, '
        '${a.z.toStringAsFixed(2)}) Å',
      );
    } else {
      title = _residueNames[r!.name] ?? r.name;
      lines.add(_residueLine(r));
      if (r.kind == ResidueKind.protein) {
        lines.add('Secondary structure: ${r.secondaryStructure.name}');
      }
    }

    return Card(
      elevation: 6,
      margin: const EdgeInsets.all(16),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: accent.withValues(alpha: 0.6), width: 2),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: accent,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white70, width: 1.5),
              ),
              child: Center(
                child: Text(
                  badge,
                  style: TextStyle(
                    color: accent.computeLuminance() > 0.5
                        ? Colors.black87
                        : Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: badge.length > 2 ? 12 : 18,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final line in lines)
                    Text(line, style: TextStyle(fontSize: 12.5, color: muted)),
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

  static String _residueLine(Residue r) {
    final kind = switch (r.kind) {
      ResidueKind.ligand => 'Ligand',
      ResidueKind.water => 'Water',
      _ => 'Residue',
    };
    return '$kind ${r.name} ${r.number} · chain ${r.chainId}';
  }
}
