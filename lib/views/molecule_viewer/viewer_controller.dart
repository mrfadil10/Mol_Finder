import 'package:flutter/material.dart';

import '../../core/services/interaction_finder.dart';
import '../../models/atom.dart';
import '../../models/interaction.dart';
import '../../models/measurement.dart';
import '../../models/molecule.dart';
import '../../models/residue.dart';
import '../../render/camera.dart';
import '../../render/interaction_painter.dart';
import '../../render/measurement_painter.dart';
import '../../render/scene.dart';
import '../../render/scene_composer.dart';
import '../../render/scene_renderer.dart';
import '../../render/sprite_atlas.dart';
import 'widgets/classic_molecule_painter.dart';

enum RendererMode {
  /// Everything in one batched, textured draw call.
  batched('Batched (1 draw call)'),

  /// The original painter: a gradient shader and draw per atom and bond.
  classic('Classic (per-atom)');

  final String label;
  const RendererMode(this.label);
}

/// State of one molecule view: camera, what is shown, selection, and the
/// renderer.
///
/// It notifies its listeners (the page) when what the controls or cards
/// show changes. Camera moves only bump [frames], which the canvas alone
/// listens to, so dragging repaints the canvas without rebuilding the page.
class ViewerController extends ChangeNotifier {
  final ValueNotifier<int> frames = ValueNotifier(0);
  final Molecule molecule;
  final OrbitCamera camera = OrbitCamera();

  ViewOptions _options;
  Scene? _scene;
  SceneRenderer? _renderer;
  SpriteAtlas? _atlas;
  String? _atlasKey;
  int _atlasRequest = 0;
  bool _disposed = false;

  /// Contacts between the focused ligand and its pocket; empty when no
  /// ligand is focused.
  List<Interaction> interactions = const [];
  Residue? _interactionsFor;
  bool showInteractions = true;

  set interactionsVisible(bool value) {
    showInteractions = value;
    notifyListeners();
  }

  /// Measure mode: taps pick atoms instead of showing their details.
  bool measuring = false;

  /// Atoms picked for the measurement in progress (up to 4).
  final List<Atom> picks = [];

  /// Measurements the user kept; they stay drawn until removed.
  final List<Measurement> pinned = [];

  Measurement? get currentMeasurement =>
      picks.length >= 2 ? Measurement(picks) : null;

  Atom? selectedAtom;
  Residue? selectedResidue;
  RendererMode rendererMode = RendererMode.batched;
  RenderStats lastStats = const RenderStats();

  ViewerController(this.molecule)
    : _options = ViewOptions.defaultsFor(molecule) {
    camera.reset(molecule.centerOfMass, molecule.boundingRadius);
    _rebuild();
  }

  ViewOptions get options => _options;
  Scene? get scene => _scene;
  SpriteAtlas? get atlas => _atlas;
  bool get isReady => _scene != null && _atlas != null;

  set options(ViewOptions value) {
    _options = value;
    if (value.representation != Representation.ballAndStick) {
      rendererMode = RendererMode.batched;
    }
    _rebuild();
  }

  set renderer(RendererMode mode) {
    rendererMode = mode;
    if (mode == RendererMode.classic &&
        _options.representation != Representation.ballAndStick) {
      _options = _options.copyWith(
        representation: Representation.ballAndStick,
        focusLigand: () => null,
      );
      _rebuild();
    } else {
      notifyListeners();
    }
  }

  void _rebuild() {
    final ligand = _options.focusLigand;
    if (!identical(ligand, _interactionsFor)) {
      _interactionsFor = ligand;
      interactions = ligand == null
          ? const []
          : InteractionFinder.find(molecule, ligand);
    }
    final scene = SceneComposer.compose(molecule, _options);
    _scene = scene;
    _renderer = SceneRenderer(scene);
    _ensureAtlas(scene.palette);
    notifyListeners();
  }

  /// Atlas images are rebuilt only when the set of sphere colors changes.
  Future<void> _ensureAtlas(List<Color> palette) async {
    final key = palette.map((c) => c.toARGB32()).join(',');
    if (key == _atlasKey && _atlas != null) return;
    final request = ++_atlasRequest;
    final atlas = await SpriteAtlas.build(palette);
    if (_disposed || request != _atlasRequest) {
      atlas.dispose();
      return;
    }
    _atlas?.dispose();
    _atlas = atlas;
    _atlasKey = key;
    notifyListeners();
  }

  /// Redraw after the camera changed.
  void repaint() => frames.value++;

  /// Selects a whole residue (from the sequence bar).
  void selectResidue(Residue? residue) {
    selectedAtom = null;
    selectedResidue = residue;
    notifyListeners();
  }

  void select(PickResult? pick) {
    if (pick == null ||
        (identical(pick.atom, selectedAtom) &&
            identical(pick.residue, selectedResidue))) {
      selectedAtom = null;
      selectedResidue = null;
    } else {
      selectedAtom = pick.atom;
      selectedResidue = pick.residue;
    }
    notifyListeners();
  }

  void setMeasuring(bool on) {
    measuring = on;
    picks.clear();
    selectedAtom = null;
    selectedResidue = null;
    notifyListeners();
  }

  /// Adds [atom] to the measurement in progress. Tapping the last picked
  /// atom again removes it; a fifth atom starts a new measurement.
  void pickForMeasurement(Atom atom) {
    if (picks.isNotEmpty && identical(picks.last, atom)) {
      picks.removeLast();
    } else {
      if (picks.length == 4) picks.clear();
      picks.add(atom);
    }
    notifyListeners();
  }

  /// Pins the measurement in progress and starts a new one.
  void keepMeasurement() {
    final m = currentMeasurement;
    if (m == null) return;
    pinned.add(m);
    picks.clear();
    notifyListeners();
  }

  void removeMeasurement(Measurement m) {
    pinned.remove(m);
    notifyListeners();
  }

  void clearMeasurements() {
    pinned.clear();
    picks.clear();
    notifyListeners();
  }

  PickResult? hitTest(Offset point, Size size) =>
      _renderer?.hitTest(point, size, camera);

  void paint(Canvas canvas, Size size) {
    _paintScene(canvas, size);
    if (showInteractions && interactions.isNotEmpty) {
      InteractionPainter.paint(canvas, size, camera, interactions);
    }
    if (picks.isNotEmpty || pinned.isNotEmpty) {
      MeasurementPainter.paint(
        canvas,
        size,
        camera,
        picks: picks,
        pinned: pinned,
      );
    }
  }

  void _paintScene(Canvas canvas, Size size) {
    final scene = _scene, atlas = _atlas, renderer = _renderer;
    if (scene == null || atlas == null || renderer == null) return;

    if (rendererMode == RendererMode.classic) {
      final watch = Stopwatch()..start();
      final atoms = scene.sphereAtoms;
      final shown = atoms.toSet();
      final bonds = molecule.bonds
          .where((b) => shown.contains(b.atom1) && shown.contains(b.atom2))
          .toList();
      ClassicMoleculePainter(
        atoms: atoms,
        bonds: bonds,
        camera: camera,
        selectedAtom: selectedAtom,
      ).paint(canvas, size);
      lastStats = RenderStats(
        spheres: atoms.length,
        cylinders: 2 * bonds.length,
        drawCalls: atoms.length * 2 + bonds.length * 2,
        cpuMilliseconds: watch.elapsedMicroseconds / 1000,
      );
      return;
    }

    lastStats = renderer.paint(
      canvas,
      size,
      camera,
      atlas,
      selectedAtom: selectedAtom,
      selectedResidue: selectedAtom == null ? selectedResidue : null,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _atlas?.dispose();
    frames.dispose();
    super.dispose();
  }
}

class ScenePainter extends CustomPainter {
  final ViewerController controller;

  ScenePainter(this.controller)
    : super(repaint: Listenable.merge([controller, controller.frames]));

  @override
  void paint(Canvas canvas, Size size) => controller.paint(canvas, size);

  @override
  bool shouldRepaint(covariant ScenePainter oldDelegate) =>
      oldDelegate.controller != controller;
}
