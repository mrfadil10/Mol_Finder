import 'package:flutter/material.dart';
import '../../core/constants/app_theme.dart';
import '../../core/services/share_service.dart';
import '../../models/atom.dart';
import '../../models/molecule.dart';
import 'render/camera.dart';
import 'render/projection.dart';
import 'widgets/atom_info_sheet.dart';
import 'widgets/molecule_painter.dart';
import 'widgets/visualizer_controls.dart';

class ProteinView extends StatefulWidget {
  final Molecule molecule;

  const ProteinView({super.key, required this.molecule});

  @override
  State<ProteinView> createState() => _ProteinViewState();
}

class _ProteinViewState extends State<ProteinView> {
  final GlobalKey _boundaryKey = GlobalKey();
  late OrbitCamera _camera;

  VisualizationMode _mode = VisualizationMode.ballAndStick;
  Atom? _selectedAtom;
  bool _showLabels = false;
  bool _highlightSameElement = true;
  bool _isSharing = false;

  // Scale & drag gesture tracking
  double _lastScale = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  late MoleculePainter _painter;

  @override
  void initState() {
    super.initState();
    _camera = OrbitCamera();
    _camera.reset(widget.molecule.centerOfMass, widget.molecule.boundingRadius);
    _updatePainter();
  }

  void _updatePainter() {
    _painter = MoleculePainter(
      molecule: widget.molecule,
      camera: _camera,
      selectedAtom: _selectedAtom,
      mode: _mode,
      showLabels: _showLabels,
      highlightSameElement: _highlightSameElement,
    );
  }

  void _onScaleStart(ScaleStartDetails details) {
    _lastScale = 1.0;
    _lastFocalPoint = details.focalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    setState(() {
      if (details.pointerCount == 1) {
        // One-finger drag: Rotate molecule around center
        final delta = details.focalPoint - _lastFocalPoint;
        _camera.rotate(delta.dx, -delta.dy);
      } else if (details.pointerCount >= 2) {
        // Pinch to zoom
        final scaleFactor = details.scale / _lastScale;
        _camera.zoom(scaleFactor);
        _lastScale = details.scale;

        // Two-finger drag: Pan camera
        final delta = details.focalPoint - _lastFocalPoint;
        _camera.addPan(delta);
      }
      _lastFocalPoint = details.focalPoint;
      _updatePainter();
    });
  }

  void _handleTapUp(TapUpDetails details) {
    final localPos = details.localPosition;
    final tappedAtom = _painter.hitTestAtom(localPos);

    setState(() {
      if (tappedAtom != null) {
        // Tapped on an atom: toggle or select
        if (_selectedAtom?.id == tappedAtom.id) {
          _selectedAtom = null;
        } else {
          _selectedAtom = tappedAtom;
        }
      } else {
        // Tapped outside: dismiss tooltip/overlay
        _selectedAtom = null;
      }
      _updatePainter();
    });
  }

  // Bonus VII.3: Center on atom when double-tapped
  void _handleDoubleTap() {
    if (_selectedAtom != null) {
      setState(() {
        _camera.target = _selectedAtom!.position;
        _camera.pan = Offset.zero;
        _updatePainter();
      });
    }
  }

  Future<void> _shareScreenshot() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      final success = await ShareService.captureAndShare(
        _boundaryKey,
        molecule: widget.molecule,
        sharePositionOrigin: origin,
      );

      if (!mounted) return;
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not generate screenshot for sharing.')),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  void _showLigandDetailsDialog() {
    final mol = widget.molecule;
    final counts = mol.elementCounts;

    showDialog(
      context: context,
      barrierColor: const Color(0xFF070911).withValues(alpha: 0.78),
      builder: (ctx) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppTheme.modalBg,
            borderRadius: BorderRadius.circular(22),
            border: Border.all(color: AppTheme.modalBorder, width: 1),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const SwiftyProteinLogoMark(size: 26),
                  const SizedBox(width: 10),
                  Text(
                    'LIGAND ${mol.id}',
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (mol.name.isNotEmpty) ...[
                Text(
                  mol.name,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(height: 10),
              ],
              Text(
                'Formula: ${mol.formula.isNotEmpty ? mol.formula : "N/A"}',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primaryLavender,
                ),
              ),
              if (mol.formulaWeight > 0)
                Text(
                  'Weight: ${mol.formulaWeight.toStringAsFixed(2)} g/mol',
                  style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
                ),
              const SizedBox(height: 10),
              Text(
                'Atoms: ${mol.atoms.length}  •  Bonds: ${mol.bonds.length}',
                style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: counts.entries.map((e) {
                  return Chip(
                    backgroundColor: AppTheme.bgDark,
                    side: const BorderSide(color: AppTheme.borderDark),
                    label: Text(
                      '${e.key}: ${e.value}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    visualDensity: VisualDensity.compact,
                  );
                }).toList(),
              ),
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryLavender,
                    foregroundColor: AppTheme.bgDark,
                  ),
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Close'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Ligand ${widget.molecule.id}'),
            if (widget.molecule.formula.isNotEmpty)
              Text(
                widget.molecule.formula,
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.normal),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.info_outline),
            tooltip: 'Ligand Details',
            onPressed: _showLigandDetailsDialog,
          ),
          IconButton(
            icon: _isSharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.share),
            tooltip: 'Share 3D View',
            onPressed: _isSharing ? null : _shareScreenshot,
          ),
        ],
      ),
      body: Stack(
        children: [
          // 3D Canvas wrapped in RepaintBoundary for high-res screenshot sharing
          RepaintBoundary(
            key: _boundaryKey,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onTapUp: _handleTapUp,
              onDoubleTap: _handleDoubleTap,
              child: SizedBox.expand(
                child: CustomPaint(
                  painter: _painter,
                ),
              ),
            ),
          ),

          // Atom Information Tooltip/Overlay (Mandatory VI.4)
          if (_selectedAtom != null)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: AtomInfoCard(
                atom: _selectedAtom!,
                onDismiss: () {
                  setState(() {
                    _selectedAtom = null;
                    _updatePainter();
                  });
                },
              ),
            ),

          // Bonus VII.1 & VII.3: Visualizer Controls (Model switch, Labels, Highlight, Reset)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: VisualizerControls(
              currentMode: _mode,
              onModeChanged: (newMode) {
                setState(() {
                  _mode = newMode;
                  _updatePainter();
                });
              },
              showLabels: _showLabels,
              onToggleLabels: (val) {
                setState(() {
                  _showLabels = val;
                  _updatePainter();
                });
              },
              highlightSameElement: _highlightSameElement,
              onToggleHighlight: (val) {
                setState(() {
                  _highlightSameElement = val;
                  _updatePainter();
                });
              },
              onResetCamera: () {
                setState(() {
                  _camera.reset(
                    widget.molecule.centerOfMass,
                    widget.molecule.boundingRadius,
                  );
                  _selectedAtom = null;
                  _updatePainter();
                });
              },
            ),
          ),
        ],
      ),
    );
  }
}
