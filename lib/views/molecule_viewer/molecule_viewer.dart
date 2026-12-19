import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';
import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../../core/services/share_service.dart';
import '../../models/molecule.dart';
import '../../models/residue.dart';
import '../../providers/auth_provider.dart';
import '../../render/scene_composer.dart';
import 'viewer_controller.dart';
import 'widgets/composition_sheet.dart';
import 'widgets/measurement_card.dart';
import 'widgets/selection_card.dart';
import 'widgets/stats_overlay.dart';
import 'widgets/view_controls.dart';

/// 3D view of a ligand or a full PDB entry.
class MoleculeViewer extends StatefulWidget {
  final Molecule molecule;

  const MoleculeViewer({super.key, required this.molecule});

  @override
  State<MoleculeViewer> createState() => _MoleculeViewerState();
}

class _MoleculeViewerState extends State<MoleculeViewer>
    with TickerProviderStateMixin {
  /// Auto-rotate speed in screen pixels of drag per second.
  static const double autoRotateSpeed = 40;

  /// How quickly a flick slows down: velocity falls by e every 1/x s.
  static const double inertiaDecay = 3.5;

  late final Ticker _motion;
  Duration _lastTick = Duration.zero;
  Offset _velocity = Offset.zero;
  bool _autoRotate = false;
  bool _touching = false;
  int _gesturePointers = 0;

  final GlobalKey _boundaryKey = GlobalKey();
  late final ViewerController _controller;
  late final AnimationController _flight;
  Vector3 _flightFromTarget = Vector3.zero();
  Vector3 _flightToTarget = Vector3.zero();
  double _flightFromDistance = 0;
  double _flightToDistance = 0;

  bool _isSharing = false;
  bool _showStats = false;
  double _lastScale = 1.0;
  Offset _lastFocalPoint = Offset.zero;

  @override
  void initState() {
    super.initState();
    _controller = ViewerController(widget.molecule)..addListener(_onChange);
    _motion = createTicker(_onMotionTick);
    _flight =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 650),
        )..addListener(() {
          final t = Curves.easeInOutCubic.transform(_flight.value);
          _controller.camera
            ..target =
                _flightFromTarget + (_flightToTarget - _flightFromTarget) * t
            ..distance =
                _flightFromDistance +
                (_flightToDistance - _flightFromDistance) * t;
          _controller.repaint();
        });
  }

  /// Rebuilds the page (not just the canvas) for changes the controls or
  /// cards show.
  void _onChange() {
    if (mounted) setState(() {});
  }

  /// Keeps the molecule turning after a flick, and spins it slowly when
  /// auto-rotate is on. The ticker only runs while something is moving.
  void _onMotionTick(Duration elapsed) {
    final dt = (elapsed - _lastTick).inMicroseconds / 1e6;
    _lastTick = elapsed;
    if (dt <= 0 || _touching) return;

    var delta = Offset.zero;
    if (_velocity.distanceSquared > 1) {
      delta += _velocity * dt;
      _velocity *= math.exp(-inertiaDecay * dt);
      if (_velocity.distance < 8) _velocity = Offset.zero;
    }
    if (_autoRotate) delta += const Offset(autoRotateSpeed, 0) * dt;

    if (delta != Offset.zero) {
      _controller.camera.rotate(delta);
      _controller.repaint();
    }
    if (!_autoRotate && _velocity == Offset.zero) _stopMotion();
  }

  void _startMotion() {
    if (_motion.isActive) return;
    _lastTick = Duration.zero;
    _motion.start();
  }

  void _stopMotion() {
    if (_motion.isActive) _motion.stop();
  }

  void _toggleAutoRotate() {
    setState(() => _autoRotate = !_autoRotate);
    if (_autoRotate) {
      _startMotion();
    } else if (_velocity == Offset.zero) {
      _stopMotion();
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _flight.dispose();
    _controller
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  void _flyTo(Vector3 target, double radius) {
    _flightFromTarget = _controller.camera.target.clone();
    _flightFromDistance = _controller.camera.distance;
    _flightToTarget = target.clone();
    _flightToDistance = math.max(12.0, radius * 2.8);
    _controller.camera.pan = Offset.zero;
    _flight.forward(from: 0);
  }

  void _focusLigand(Residue? ligand) {
    _controller.options = _controller.options.copyWith(
      focusLigand: () => ligand,
      representation: ligand != null ? Representation.cartoon : null,
    );
    if (ligand != null) {
      final (center, radius) = SceneComposer.focusFrame(ligand);
      _flyTo(center, radius);
    } else {
      _flyTo(widget.molecule.centerOfMass, widget.molecule.boundingRadius);
    }
  }

  void _onScaleStart(ScaleStartDetails details) {
    _flight.stop();
    _touching = true;
    _velocity = Offset.zero;
    _gesturePointers = details.pointerCount;
    _lastScale = 1.0;
    _lastFocalPoint = details.focalPoint;
  }

  void _onScaleUpdate(ScaleUpdateDetails details) {
    final camera = _controller.camera;
    final delta = details.focalPoint - _lastFocalPoint;
    if (details.pointerCount > _gesturePointers) {
      _gesturePointers = details.pointerCount;
    }
    if (details.pointerCount == 1) {
      camera.rotate(delta); // the molecule follows the finger
    } else {
      camera.zoom(details.scale / _lastScale);
      _lastScale = details.scale;
      camera.addPan(delta);
    }
    _lastFocalPoint = details.focalPoint;
    _controller.repaint();
  }

  void _onScaleEnd(ScaleEndDetails details) {
    _touching = false;
    // Only one-finger drags (rotation) carry on; pinches and pans stop.
    if (_gesturePointers == 1) {
      _velocity = details.velocity.pixelsPerSecond;
    }
    if (_velocity != Offset.zero || _autoRotate) _startMotion();
  }

  void _onTapUp(TapUpDetails details) {
    final box = _boundaryKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null) return;
    final pick = _controller.hitTest(details.localPosition, box.size);
    if (_controller.measuring) {
      // Measurements are between atoms; cartoon taps pick residues only.
      final atom = pick?.atom;
      if (atom != null) _controller.pickForMeasurement(atom);
      return;
    }
    _controller.select(pick);
  }

  void _resetCamera() {
    _controller.select(null);
    final options = _controller.options;
    if (options.focusLigand != null) {
      _focusLigand(null);
    } else {
      _controller.camera.reset(
        widget.molecule.centerOfMass,
        widget.molecule.boundingRadius,
      );
      _controller.repaint();
    }
  }

  Future<void> _shareScreenshot() async {
    if (_isSharing) return;
    setState(() => _isSharing = true);
    try {
      final box = context.findRenderObject() as RenderBox?;
      final origin = box != null
          ? box.localToGlobal(Offset.zero) & box.size
          : null;
      // The share sheet takes focus from the app; that must not lock it.
      final success = await context.read<AuthProvider>().withoutAutoLock(
        () => ShareService.captureAndShare(
          _boundaryKey,
          molecule: widget.molecule,
          sharePositionOrigin: origin,
        ),
      );
      if (!mounted) return;
      if (!success) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Could not generate screenshot for sharing.'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final molecule = widget.molecule;
    final isStructure = molecule.kind == MoleculeKind.structure;
    final subtitle = isStructure ? molecule.name : molecule.formula;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          children: [
            Text(isStructure ? molecule.id : 'Ligand ${molecule.id}'),
            if (subtitle.isNotEmpty)
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.straighten),
            tooltip: _controller.measuring ? 'Done measuring' : 'Measure',
            isSelected: _controller.measuring,
            onPressed: () => _controller.setMeasuring(!_controller.measuring),
          ),
          IconButton(
            icon: const Icon(Icons.center_focus_strong),
            tooltip: 'Reset camera',
            onPressed: _resetCamera,
          ),
          IconButton(
            icon: _isSharing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.share),
            tooltip: 'Share 3D view',
            onPressed: _isSharing ? null : _shareScreenshot,
          ),
          PopupMenuButton<_MenuItem>(
            tooltip: 'More',
            onSelected: (item) => switch (item) {
              _MenuItem.composition => CompositionSheet.show(
                context,
                widget.molecule,
              ),
              _MenuItem.autoRotate => _toggleAutoRotate(),
              _MenuItem.performance => setState(() => _showStats = !_showStats),
            },
            itemBuilder: (_) => [
              const PopupMenuItem(
                value: _MenuItem.composition,
                child: ListTile(
                  leading: Icon(Icons.science_outlined),
                  title: Text('Composition'),
                ),
              ),
              CheckedPopupMenuItem(
                value: _MenuItem.autoRotate,
                checked: _autoRotate,
                child: const Text('Auto-rotate'),
              ),
              CheckedPopupMenuItem(
                value: _MenuItem.performance,
                checked: _showStats,
                child: const Text('Performance'),
              ),
            ],
          ),
        ],
      ),
      body: Stack(
        children: [
          RepaintBoundary(
            key: _boundaryKey,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onScaleStart: _onScaleStart,
              onScaleUpdate: _onScaleUpdate,
              onScaleEnd: _onScaleEnd,
              onTapUp: _onTapUp,
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: SizedBox.expand(
                  child: CustomPaint(painter: ScenePainter(_controller)),
                ),
              ),
            ),
          ),
          if (!_controller.isReady)
            const Center(child: CircularProgressIndicator()),
          if (_controller.measuring)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: MeasurementCard(controller: _controller),
            )
          else if (_controller.selectedAtom != null ||
              _controller.selectedResidue != null)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: SelectionCard(
                atom: _controller.selectedAtom,
                residue: _controller.selectedResidue,
                onDismiss: () => _controller.select(null),
              ),
            ),
          if (_showStats)
            Positioned(
              right: 12,
              bottom: 12 + ViewControls.estimatedHeight(molecule),
              child: StatsOverlay(controller: _controller),
            ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ViewControls(
              controller: _controller,
              onFocusLigand: _focusLigand,
            ),
          ),
        ],
      ),
    );
  }
}

enum _MenuItem { composition, autoRotate, performance }
