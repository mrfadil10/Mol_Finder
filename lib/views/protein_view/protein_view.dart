import 'package:flutter/material.dart';
import '../../core/constants/app_theme.dart';
import '../../core/services/preferences_service.dart';
import '../../core/services/share_service.dart';
import '../../models/atom.dart';
import '../../models/bond.dart';
import '../../models/molecule.dart';
import '../comparison/comparison_view.dart';
import 'render/camera.dart';
import 'render/projection.dart';
import 'widgets/atom_info_sheet.dart';
import 'widgets/bond_info_sheet.dart';
import 'widgets/molecule_painter.dart';
import 'widgets/visualizer_controls.dart';

class ProteinView extends StatefulWidget {
  final Molecule molecule;

  const ProteinView({super.key, required this.molecule});

  @override
  State<ProteinView> createState() => _ProteinViewState();
}

class _ProteinViewState extends State<ProteinView>
    with SingleTickerProviderStateMixin {
  final GlobalKey _boundaryKey = GlobalKey();
  late OrbitCamera _camera;

  VisualizationMode _mode = VisualizationMode.ballAndStick;
  Atom? _selectedAtom;
  Bond? _selectedBond;
  bool _showLabels = false;
  bool _highlightSameElement = true;
  bool _isSharing = false;

  // Bonus VII.3: Measurement Tool
  bool _isMeasuring = false;
  Atom? _measureAtom1;
  Atom? _measureAtom2;

  // Bonus VII.3 & VII.5: Turntable Auto-Rotation
  late AnimationController _turntableController;
  bool _isAutoRotating = false;

  // Scale & drag gesture tracking
  double _lastScale = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  late MoleculePainter _painter;

  @override
  void initState() {
    super.initState();
    _camera = OrbitCamera();
    _camera.reset(widget.molecule.centerOfMass, widget.molecule.boundingRadius);

    _turntableController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 10),
    )..addListener(() {
        if (_isAutoRotating) {
          setState(() {
            _camera.rotate(1.2, 0.0);
            _updatePainter();
          });
        }
      });

    _loadUserPreferences();
    _updatePainter();
  }

  Future<void> _loadUserPreferences() async {
    final mode = await PreferencesService.getDefaultMode();
    final autoRot = await PreferencesService.isAutoRotateEnabled();
    if (!mounted) return;
    setState(() {
      _mode = mode;
      _isAutoRotating = autoRot;
      if (autoRot) _turntableController.repeat();
      _updatePainter();
    });
  }

  @override
  void dispose() {
    _turntableController.dispose();
    super.dispose();
  }

  void _updatePainter() {
    final (Atom, Atom)? measured = (_measureAtom1 != null && _measureAtom2 != null)
        ? (_measureAtom1!, _measureAtom2!)
        : null;

    _painter = MoleculePainter(
      molecule: widget.molecule,
      camera: _camera,
      selectedAtom: _selectedAtom,
      selectedBond: _selectedBond,
      measuredAtoms: measured,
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
      if (_isMeasuring) {
        if (tappedAtom != null) {
          if (_measureAtom1 == null) {
            _measureAtom1 = tappedAtom;
            _selectedAtom = tappedAtom;
          } else if (_measureAtom1!.id == tappedAtom.id) {
            _measureAtom1 = null;
            _measureAtom2 = null;
          } else {
            _measureAtom2 = tappedAtom;
          }
        }
      } else {
        if (tappedAtom != null) {
          // Tapped an atom
          if (_selectedAtom?.id == tappedAtom.id) {
            _selectedAtom = null;
          } else {
            _selectedAtom = tappedAtom;
            _selectedBond = null;
          }
        } else {
          // Try hit-testing a bond (Bonus VII.3)
          final tappedBond = _painter.hitTestBond(localPos);
          if (tappedBond != null) {
            _selectedBond = tappedBond;
            _selectedAtom = null;
          } else {
            _selectedAtom = null;
            _selectedBond = null;
          }
        }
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

  Future<void> _shareScreenshot({bool isJpeg = false}) async {
    if (_isSharing) return;
    setState(() => _isSharing = true);

    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null ? box.localToGlobal(Offset.zero) & box.size : null;

      final success = await ShareService.captureAndShare(
        _boundaryKey,
        molecule: widget.molecule,
        isJpeg: isJpeg,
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

  void _showShareFormatModal() {
    showModalBottomSheet(
      context: context,
      backgroundColor: AppTheme.modalBg,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'EXPORT & SHARE FORMAT',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: AppTheme.primaryLavender,
                  letterSpacing: 0.8,
                ),
              ),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.image, color: AppTheme.atomMint),
                title: const Text('Share as PNG Image (Lossless HD)'),
                subtitle: const Text('Crisp transparent-compatible graphics', style: TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareScreenshot(isJpeg: false);
                },
              ),
              const Divider(),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.photo, color: AppTheme.primaryLavender),
                title: const Text('Share as JPEG Image (Photo Standard)'),
                subtitle: const Text('Compact photographic compression', style: TextStyle(fontSize: 12)),
                onTap: () {
                  Navigator.pop(ctx);
                  _shareScreenshot(isJpeg: true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showLigandDetailsDialog() {
    final mol = widget.molecule;
    final counts = mol.elementCounts;

    showDialog(
      context: context,
      barrierColor: const Color(0xFF060907).withValues(alpha: 0.82),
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
            icon: const Icon(Icons.compare_arrows),
            tooltip: 'Compare Molecule',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => ComparisonView(moleculeA: widget.molecule),
                ),
              );
            },
          ),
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
            onPressed: _isSharing ? null : _showShareFormatModal,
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
          if (_selectedAtom != null && !_isMeasuring)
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

          // Bond Information Tooltip/Overlay (Bonus VII.3)
          if (_selectedBond != null && !_isMeasuring)
            Positioned(
              top: 10,
              left: 10,
              right: 10,
              child: BondInfoCard(
                bond: _selectedBond!,
                onDismiss: () {
                  setState(() {
                    _selectedBond = null;
                    _updatePainter();
                  });
                },
              ),
            ),

          // Measurement Tool Active Banner (Bonus VII.3)
          if (_isMeasuring)
            Positioned(
              top: 10,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                decoration: BoxDecoration(
                  color: AppTheme.surfaceDark.withValues(alpha: 0.95),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppTheme.atomMint),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.straighten, color: AppTheme.atomMint, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _measureAtom1 == null
                            ? 'Tap first atom to measure'
                            : _measureAtom2 == null
                                ? 'Tap second atom to measure distance'
                                : 'Distance: ${_measureAtom1!.position.distanceTo(_measureAtom2!.position).toStringAsFixed(3)} Å',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () {
                        setState(() {
                          _isMeasuring = false;
                          _measureAtom1 = null;
                          _measureAtom2 = null;
                          _updatePainter();
                        });
                      },
                    ),
                  ],
                ),
              ),
            ),

          // Bonus VII.1 & VII.3: Visualizer Controls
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
              isMeasuring: _isMeasuring,
              onToggleMeasure: (val) {
                setState(() {
                  _isMeasuring = val;
                  if (!val) {
                    _measureAtom1 = null;
                    _measureAtom2 = null;
                  }
                  _updatePainter();
                });
              },
              isAutoRotating: _isAutoRotating,
              onToggleAutoRotate: (val) {
                setState(() {
                  _isAutoRotating = val;
                  if (val) {
                    _turntableController.repeat();
                  } else {
                    _turntableController.stop();
                  }
                });
              },
              onResetCamera: () {
                setState(() {
                  _camera.reset(
                    widget.molecule.centerOfMass,
                    widget.molecule.boundingRadius,
                  );
                  _selectedAtom = null;
                  _selectedBond = null;
                  _measureAtom1 = null;
                  _measureAtom2 = null;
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
