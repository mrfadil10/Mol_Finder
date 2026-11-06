import 'package:flutter/material.dart';
import '../../models/atom.dart';
import '../../models/molecule.dart';
import '../../core/services/share_service.dart';
import 'render/camera.dart';
import 'widgets/atom_info_sheet.dart';
import 'widgets/molecule_painter.dart';

class ProteinView extends StatefulWidget {
  final Molecule molecule;

  const ProteinView({super.key, required this.molecule});

  @override
  State<ProteinView> createState() => _ProteinViewState();
}

class _ProteinViewState extends State<ProteinView> {
  final GlobalKey _boundaryKey = GlobalKey();
  late OrbitCamera _camera;

  Atom? _selectedAtom;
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Column(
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
            icon: const Icon(Icons.center_focus_strong),
            tooltip: 'Reset Camera',
            onPressed: () {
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
              child: SizedBox.expand(
                child: CustomPaint(
                  painter: _painter,
                ),
              ),
            ),
          ),

          // Atom Information Tooltip/Overlay (Mandatory VI.4)
          // Displays when an atom is tapped, disappears when tapped outside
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
        ],
      ),
    );
  }
}
