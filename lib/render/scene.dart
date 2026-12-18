import 'dart:typed_data';
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart';

import '../models/atom.dart';
import '../models/residue.dart';

/// Everything to draw, in molecule space (Å). Built once whenever what is
/// shown changes (representation, colors, focus), then projected every
/// frame by the renderer.
class Scene {
  // Spheres (atoms).
  final Float32List sphereCenters; // x, y, z per sphere
  final Float32List sphereRadii;
  final Uint16List sphereCells; // index into [palette] / atlas cell
  final List<Atom> sphereAtoms;

  // Cylinders (half bonds, each in its atom's color).
  final Float32List cylinderEnds; // ax, ay, az, bx, by, bz per cylinder
  final Float32List cylinderRadii;
  final Int32List cylinderColors;

  // Triangle mesh (cartoon ribbons and tubes).
  final Float32List meshPositions; // x, y, z per vertex
  final Float32List meshNormals; // x, y, z per vertex
  final Int32List meshColors; // ARGB per vertex
  final Uint32List meshTriangles; // 3 vertex indices per triangle
  final Float32List faceNormals; // x, y, z per triangle, outward

  // Pick targets for things drawn as mesh: one point per residue.
  final Float32List tracePoints;
  final List<Residue> traceResidues;

  /// Every sphere color, for the sprite atlas.
  final List<Color> palette;

  final Vector3 center;
  final double radius;

  Scene({
    required this.sphereCenters,
    required this.sphereRadii,
    required this.sphereCells,
    required this.sphereAtoms,
    required this.cylinderEnds,
    required this.cylinderRadii,
    required this.cylinderColors,
    required this.meshPositions,
    required this.meshNormals,
    required this.meshColors,
    required this.meshTriangles,
    required this.faceNormals,
    required this.tracePoints,
    required this.traceResidues,
    required this.palette,
    required this.center,
    required this.radius,
  });

  int get sphereCount => sphereRadii.length;
  int get cylinderCount => cylinderRadii.length;
  int get triangleCount => meshTriangles.length ~/ 3;
  int get vertexCount => meshPositions.length ~/ 3;
}

/// Accumulates geometry, then freezes it into a [Scene].
class SceneBuilder {
  final _sphereCenters = <double>[];
  final _sphereRadii = <double>[];
  final _sphereCells = <int>[];
  final _sphereAtoms = <Atom>[];
  final _palette = <Color>[];
  final _paletteIndex = <Color, int>{};

  final _cylinderEnds = <double>[];
  final _cylinderRadii = <double>[];
  final _cylinderColors = <int>[];

  final _positions = <double>[];
  final _normals = <double>[];
  final _colors = <int>[];
  final _triangles = <int>[];
  final _faceNormals = <double>[];

  final _tracePoints = <double>[];
  final _traceResidues = <Residue>[];

  void addSphere(Atom atom, double radius, Color color) {
    final p = atom.position;
    _sphereCenters.addAll([p.x, p.y, p.z]);
    _sphereRadii.add(radius);
    _sphereCells.add(
      _paletteIndex.putIfAbsent(color, () {
        _palette.add(color);
        return _palette.length - 1;
      }),
    );
    _sphereAtoms.add(atom);
  }

  void addCylinder(Vector3 a, Vector3 b, double radius, Color color) {
    _cylinderEnds.addAll([a.x, a.y, a.z, b.x, b.y, b.z]);
    _cylinderRadii.add(radius);
    _cylinderColors.add(color.toARGB32());
  }

  /// Adds a vertex and returns its index.
  int addVertex(Vector3 position, Vector3 normal, Color color) {
    _positions.addAll([position.x, position.y, position.z]);
    _normals.addAll([normal.x, normal.y, normal.z]);
    _colors.add(color.toARGB32());
    return _colors.length - 1;
  }

  Vector3 vertexPosition(int i) =>
      Vector3(_positions[3 * i], _positions[3 * i + 1], _positions[3 * i + 2]);

  /// Adds a triangle. The winding is fixed up so that the face normal
  /// points the same way as the vertex normals (outward), which is what
  /// back-face culling relies on.
  void addTriangle(int a, int b, int c) {
    Vector3 pos(int i) => Vector3(
      _positions[3 * i],
      _positions[3 * i + 1],
      _positions[3 * i + 2],
    );
    Vector3 nor(int i) =>
        Vector3(_normals[3 * i], _normals[3 * i + 1], _normals[3 * i + 2]);

    final pa = pos(a), pb = pos(b), pc = pos(c);
    var face = (pb - pa).cross(pc - pa);
    if (face.length2 < 1e-12) return; // degenerate
    face.normalize();
    final average = nor(a) + nor(b) + nor(c);
    if (face.dot(average) < 0) {
      face = -face;
      _triangles.addAll([a, c, b]);
    } else {
      _triangles.addAll([a, b, c]);
    }
    _faceNormals.addAll([face.x, face.y, face.z]);
  }

  void addTracePoint(Vector3 p, Residue residue) {
    _tracePoints.addAll([p.x, p.y, p.z]);
    _traceResidues.add(residue);
  }

  Scene build({required Vector3 center, required double radius}) {
    return Scene(
      sphereCenters: Float32List.fromList(_sphereCenters),
      sphereRadii: Float32List.fromList(_sphereRadii),
      sphereCells: Uint16List.fromList(_sphereCells),
      sphereAtoms: List.unmodifiable(_sphereAtoms),
      cylinderEnds: Float32List.fromList(_cylinderEnds),
      cylinderRadii: Float32List.fromList(_cylinderRadii),
      cylinderColors: Int32List.fromList(_cylinderColors),
      meshPositions: Float32List.fromList(_positions),
      meshNormals: Float32List.fromList(_normals),
      meshColors: Int32List.fromList(_colors),
      meshTriangles: Uint32List.fromList(_triangles),
      faceNormals: Float32List.fromList(_faceNormals),
      tracePoints: Float32List.fromList(_tracePoints),
      traceResidues: List.unmodifiable(_traceResidues),
      palette: List.unmodifiable(_palette),
      center: center,
      radius: radius,
    );
  }
}
