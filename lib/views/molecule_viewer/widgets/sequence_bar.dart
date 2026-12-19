import 'package:swifty_protein/core/constants/app_theme.dart';
import 'package:flutter/material.dart';

import '../../../core/constants/residue_codes.dart';
import '../../../models/molecule.dart';
import '../../../models/residue.dart';
import '../../../render/scene_composer.dart';
import '../viewer_controller.dart';

/// The chains as one-letter sequences, tinted like the 3D view. Tapping a
/// residue selects it; selecting one in 3D scrolls the bar to it.
class SequenceBar extends StatefulWidget {
  final ViewerController controller;
  final ValueChanged<Residue> onResidueTap;

  const SequenceBar({
    super.key,
    required this.controller,
    required this.onResidueTap,
  });

  static const double height = 40;
  static const double cellWidth = 15;
  static const double headerWidth = 34;

  /// Polymer chains, which have a sequence to show.
  static List<Chain> chainsOf(Molecule m) => [
    for (final c in m.chains)
      if (c.kind == ResidueKind.protein || c.kind == ResidueKind.nucleic) c,
  ];

  @override
  State<SequenceBar> createState() => _SequenceBarState();
}

/// A chain header or a residue.
class _Item {
  final Chain? header;
  final Residue? residue;
  final double offset;

  const _Item.header(Chain this.header, this.offset) : residue = null;
  const _Item.residue(Residue this.residue, this.offset) : header = null;

  double get extent =>
      header != null ? SequenceBar.headerWidth : SequenceBar.cellWidth;
}

class _SequenceBarState extends State<SequenceBar> {
  final _scroll = ScrollController();
  late List<_Item> _items;
  late Map<Residue, int> _index;
  Residue? _shown;

  @override
  void initState() {
    super.initState();
    _buildItems();
    widget.controller.addListener(_onControllerChange);
  }

  void _buildItems() {
    _items = [];
    _index = {};
    var offset = 0.0;
    for (final chain in SequenceBar.chainsOf(widget.controller.molecule)) {
      _items.add(_Item.header(chain, offset));
      offset += SequenceBar.headerWidth;
      for (final r in chain.residues) {
        _index[r] = _items.length;
        _items.add(_Item.residue(r, offset));
        offset += SequenceBar.cellWidth;
      }
    }
  }

  /// Follows selections made in the 3D view.
  void _onControllerChange() {
    final selected = widget.controller.selectedResidue;
    if (identical(selected, _shown)) return;
    _shown = selected;
    final i = selected == null ? null : _index[selected];
    if (i == null || !_scroll.hasClients) return;
    final position = _scroll.position;
    final target =
        (_items[i].offset -
                position.viewportDimension / 2 +
                SequenceBar.cellWidth / 2)
            .clamp(0.0, position.maxScrollExtent);
    if ((target - position.pixels).abs() < 1) return;
    _scroll.animateTo(
      target,
      duration: const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChange);
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = widget.controller;
    final palette = ResiduePalette(
      controller.molecule,
      controller.options.colorMode,
    );
    final selected = controller.selectedResidue;
    final theme = Theme.of(context);
    final muted = theme.colorScheme.onSurfaceVariant;

    return Container(
      height: SequenceBar.height,
      color: theme.colorScheme.surface.withValues(alpha: 0.85),
      child: ListView.builder(
        controller: _scroll,
        scrollDirection: Axis.horizontal,
        itemCount: _items.length,
        itemExtentBuilder: (i, _) =>
            i < _items.length ? _items[i].extent : null,
        padding: const EdgeInsets.symmetric(horizontal: 6),
        itemBuilder: (context, i) {
          final item = _items[i];
          final chain = item.header;
          if (chain != null) {
            return Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: palette.chain(chain.id).withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  chain.id,
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: palette.chain(chain.id),
                  ),
                ),
              ),
            );
          }
          final r = item.residue!;
          final color = palette.residue(r);
          final isSelected = identical(r, selected);
          final numbered = int.tryParse(r.number)?.remainder(10) == 0;
          return Semantics(
            label: '${r.name} ${r.number}, chain ${r.chainId}',
            button: true,
            selected: isSelected,
            // The letter would be read after the label; it adds nothing.
            excludeSemantics: true,
            child: InkWell(
              onTap: () => widget.onResidueTap(r),
              child: Column(
                children: [
                  SizedBox(
                    height: 13,
                    child: numbered
                        ? OverflowBox(
                            maxWidth: 40,
                            child: Text(
                              r.number,
                              style: TextStyle(fontSize: 8, color: muted),
                            ),
                          )
                        : null,
                  ),
                  Container(
                    width: SequenceBar.cellWidth - 1,
                    height: 22,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: isSelected ? color : color.withValues(alpha: 0.16),
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Text(
                      ResidueCodes.oneLetter(r.name),
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: isSelected ? AppTheme.background : color,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
