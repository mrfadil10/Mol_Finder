import 'package:swifty_protein/core/constants/app_theme.dart';

import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:vector_math/vector_math_64.dart' show Vector3;

import '../models/atom.dart';
import '../models/residue.dart';
import 'camera.dart';
import 'scene.dart';
import 'sprite_atlas.dart';

class RenderStats {
  final int spheres;
  final int cylinders;
  final int triangles;
  final int drawCalls;
  final double cpuMilliseconds;

  const RenderStats({
    this.spheres = 0,
    this.cylinders = 0,
    this.triangles = 0,
    this.drawCalls = 0,
    this.cpuMilliseconds = 0,
  });

  /// Triangles sent to the GPU: two per sprite quad plus the mesh.
  int get gpuTriangles => 2 * (spheres + cylinders) + triangles;
}

class PickResult {
  final Atom? atom;
  final Residue? residue;

  const PickResult({this.atom, this.residue});
}

/// Draws a [Scene] in one `drawVertices` call per frame.
///
/// Each frame it projects every sphere, cylinder and mesh triangle with the
/// camera, drops back-facing and off-screen ones, sorts everything far to
/// near (painter's algorithm: Flutter's canvas has no depth buffer), and
/// writes one triangle list. Spheres and cylinders become quads textured
/// from the [SpriteAtlas]; mesh triangles sample its white patch and carry
/// lighting in their vertex colors. Distance fog darkens what is further
/// back.
class SceneRenderer {
  final Scene scene;

  SceneRenderer(this.scene);

  // Toward the light in view space (x right, y down, z away from the
  // viewer): upper-left, in front. Matches the sprite shader.
  static final Vector3 _light = Vector3(-0.40, -0.55, -0.73)..normalize();
  static final Vector3 _halfway = (_light + Vector3(0, 0, -1))..normalize();
  static const double _nearPlane = 0.5;
  static const double _fogStrength = 0.55;
  static const int _depthBuckets = 65536; // 16-bit depth for sorting

  // Buffers reused across frames.
  Float32List _positions = Float32List(0);
  Float32List _texCoords = Float32List(0);
  Int32List _colors = Int32List(0);
  // Visible items this frame: their index and quantized depth, and the
  // draw order produced by the counting sort.
  Int32List _items = Int32List(0);
  Uint16List _buckets = Uint16List(0);
  Int32List _order = Int32List(0);
  final Int32List _bucketStarts = Int32List(_depthBuckets + 1);
  Float32List _sx = Float32List(0), _sy = Float32List(0);
  Float32List _sr = Float32List(0), _sd = Float32List(0);
  Float32List _cq = Float32List(0), _cd = Float32List(0);
  Float32List _vx = Float32List(0), _vy = Float32List(0);
  Float32List _vz = Float32List(0), _vsx = Float32List(0);
  Float32List _vsy = Float32List(0);
  Int32List _vc = Int32List(0);

  /// Draws the scene and returns what was drawn.
  RenderStats paint(
    Canvas canvas,
    Size size,
    OrbitCamera camera,
    SpriteAtlas atlas, {
    Atom? selectedAtom,
    Residue? selectedResidue,
  }) {
    final watch = Stopwatch()..start();
    final p = _Projector(camera, size);

    // Fog range: the scene's depth extent around its center.
    final centerDepth = p.depthOf(scene.center);
    final fogNear = centerDepth - scene.radius;
    final fogSpan = math.max(1e-3, 2 * scene.radius);
    double fog(double depth) =>
        1 - _fogStrength * ((depth - fogNear) / fogSpan).clamp(0.0, 1.0);

    final s = scene.sphereCount;
    final c = scene.cylinderCount;
    final t = scene.triangleCount;
    _ensureFrameBuffers(s, c, scene.vertexCount, s + c + t);

    // Depth to sort bucket: 0 is furthest back, so ascending order is far
    // to near.
    final quantum =
        (_depthBuckets - 1) / math.max(1e-3, 2.2 * scene.radius + 1);
    final farDepth = centerDepth + 1.1 * scene.radius + 0.5;
    var count = 0;
    void addItem(double depth, int index) {
      final q = ((farDepth - depth) * quantum).floor();
      _items[count] = index;
      _buckets[count] = q < 0
          ? 0
          : (q >= _depthBuckets ? _depthBuckets - 1 : q);
      count++;
    }

    final w = size.width, h = size.height;

    // Spheres.
    for (var i = 0; i < s; i++) {
      p.project(
        scene.sphereCenters[3 * i],
        scene.sphereCenters[3 * i + 1],
        scene.sphereCenters[3 * i + 2],
      );
      if (p.depth < _nearPlane) continue;
      final r = scene.sphereRadii[i] * p.scale;
      if (p.sx + r < 0 || p.sx - r > w || p.sy + r < 0 || p.sy - r > h) {
        continue;
      }
      _sx[i] = p.sx;
      _sy[i] = p.sy;
      _sr[i] = r;
      _sd[i] = p.depth;
      addItem(p.depth, i);
    }

    // Cylinders: screen-aligned quads, turned so their lit side faces the
    // light.
    for (var i = 0; i < c; i++) {
      final e = 6 * i;
      p.project(
        scene.cylinderEnds[e],
        scene.cylinderEnds[e + 1],
        scene.cylinderEnds[e + 2],
      );
      final ax = p.sx, ay = p.sy, ad = p.depth, ascale = p.scale;
      p.project(
        scene.cylinderEnds[e + 3],
        scene.cylinderEnds[e + 4],
        scene.cylinderEnds[e + 5],
      );
      final bx = p.sx, by = p.sy, bd = p.depth, bscale = p.scale;
      if (ad < _nearPlane || bd < _nearPlane) continue;
      final dx = bx - ax, dy = by - ay;
      final length = math.sqrt(dx * dx + dy * dy);
      if (length < 0.01) continue; // seen end-on: hidden by its atom
      var nx = -dy / length, ny = dx / length;
      if (nx * _light.x + ny * _light.y < 0) {
        nx = -nx;
        ny = -ny;
      }
      final ra = scene.cylinderRadii[i] * ascale;
      final rb = scene.cylinderRadii[i] * bscale;
      if (math.max(ax, bx) + ra < 0 ||
          math.min(ax, bx) - ra > w ||
          math.max(ay, by) + ra < 0 ||
          math.min(ay, by) - ra > h) {
        continue;
      }
      final q = 8 * i;
      _cq[q] = ax + nx * ra; // lit edge, a
      _cq[q + 1] = ay + ny * ra;
      _cq[q + 2] = bx + nx * rb; // lit edge, b
      _cq[q + 3] = by + ny * rb;
      _cq[q + 4] = bx - nx * rb; // shadow edge, b
      _cq[q + 5] = by - ny * rb;
      _cq[q + 6] = ax - nx * ra; // shadow edge, a
      _cq[q + 7] = ay - ny * ra;
      _cd[i] = (ad + bd) / 2;
      addItem(_cd[i], s + i);
    }

    // Mesh vertices: project and light.
    final v = scene.vertexCount;
    for (var i = 0; i < v; i++) {
      p.project(
        scene.meshPositions[3 * i],
        scene.meshPositions[3 * i + 1],
        scene.meshPositions[3 * i + 2],
      );
      _vx[i] = p.vx;
      _vy[i] = p.vy;
      _vz[i] = p.depth;
      _vsx[i] = p.sx;
      _vsy[i] = p.sy;
      p.rotate(
        scene.meshNormals[3 * i],
        scene.meshNormals[3 * i + 1],
        scene.meshNormals[3 * i + 2],
      );
      final diffuse = math.max(0.0, p.dot(_light));
      // x^32 by squaring: math.pow per vertex was a large share of the frame.
      var specular = math.max(0.0, p.dot(_halfway));
      specular *= specular;
      specular *= specular;
      specular *= specular;
      specular *= specular;
      specular *= specular * 0.35;
      final f = fog(p.depth);
      _vc[i] = _shade(
        scene.meshColors[i],
        (0.32 + 0.68 * diffuse) * f,
        specular * f,
      );
    }

    // Mesh triangles: cull back faces and anything crossing the near plane.
    var visibleTriangles = 0;
    final tris = scene.meshTriangles;
    for (var i = 0; i < t; i++) {
      final a = tris[3 * i], b = tris[3 * i + 1], cc = tris[3 * i + 2];
      if (_vz[a] < _nearPlane || _vz[b] < _nearPlane || _vz[cc] < _nearPlane) {
        continue;
      }
      p.rotate(
        scene.faceNormals[3 * i],
        scene.faceNormals[3 * i + 1],
        scene.faceNormals[3 * i + 2],
      );
      // Front-facing when the normal points toward the eye. The eye sits at
      // view-space z = -distance, so (eye - vertex) = (-x, -y, -depth).
      if (-p.nx * _vx[a] - p.ny * _vy[a] - p.nz * _vz[a] <= 0) continue;
      final ax = _vsx[a], bx = _vsx[b], cx = _vsx[cc];
      final ay = _vsy[a], by = _vsy[b], cy = _vsy[cc];
      if (math.max(ax, math.max(bx, cx)) < 0 ||
          math.min(ax, math.min(bx, cx)) > w ||
          math.max(ay, math.max(by, cy)) < 0 ||
          math.min(ay, math.min(by, cy)) > h) {
        continue;
      }
      visibleTriangles++;
      addItem((_vz[a] + _vz[b] + _vz[cc]) / 3, s + c + i);
    }

    // Far to near: a counting sort on the 16-bit depth buckets, linear in
    // the item count. (A comparison sort of ~40k keys took 14 ms a frame.)
    final starts = _bucketStarts..fillRange(0, _depthBuckets + 1, 0);
    for (var k = 0; k < count; k++) {
      starts[_buckets[k] + 1]++;
    }
    for (var b = 1; b <= _depthBuckets; b++) {
      starts[b] += starts[b - 1];
    }
    for (var k = 0; k < count; k++) {
      _order[starts[_buckets[k]]++] = _items[k];
    }

    // Emit one triangle list.
    var visibleSpheres = 0, visibleCylinders = 0;
    var vertexTotal = 0;
    for (var k = 0; k < count; k++) {
      final index = _order[k];
      if (index < s) {
        visibleSpheres++;
        vertexTotal += 6;
      } else if (index < s + c) {
        visibleCylinders++;
        vertexTotal += 6;
      } else {
        vertexTotal += 3;
      }
    }
    _ensureOutputBuffers(vertexTotal);

    final cyl = atlas.cylinderCell.deflate(SpriteAtlas.margin);
    final white = atlas.whiteTexel;
    var o = 0; // output vertex
    void put(double x, double y, double u, double tv, int color) {
      _positions[2 * o] = x;
      _positions[2 * o + 1] = y;
      _texCoords[2 * o] = u;
      _texCoords[2 * o + 1] = tv;
      _colors[o] = color;
      o++;
    }

    for (var k = 0; k < count; k++) {
      final index = _order[k];
      if (index < s) {
        final half = _sr[index] * SpriteAtlas.spriteScale;
        final x0 = _sx[index] - half, x1 = _sx[index] + half;
        final y0 = _sy[index] - half, y1 = _sy[index] + half;
        final cell = atlas.sphereCell(scene.sphereCells[index]);
        final g = (255 * fog(_sd[index])).round();
        final color = _gray(g);
        put(x0, y0, cell.left, cell.top, color);
        put(x1, y0, cell.right, cell.top, color);
        put(x1, y1, cell.right, cell.bottom, color);
        put(x0, y0, cell.left, cell.top, color);
        put(x1, y1, cell.right, cell.bottom, color);
        put(x0, y1, cell.left, cell.bottom, color);
      } else if (index < s + c) {
        final i = index - s;
        final q = 8 * i;
        final color = _shade(scene.cylinderColors[i], fog(_cd[i]), 0);
        put(_cq[q], _cq[q + 1], cyl.left, cyl.top, color);
        put(_cq[q + 2], _cq[q + 3], cyl.right, cyl.top, color);
        put(_cq[q + 4], _cq[q + 5], cyl.right, cyl.bottom, color);
        put(_cq[q], _cq[q + 1], cyl.left, cyl.top, color);
        put(_cq[q + 4], _cq[q + 5], cyl.right, cyl.bottom, color);
        put(_cq[q + 6], _cq[q + 7], cyl.left, cyl.bottom, color);
      } else {
        final i = index - s - c;
        for (var j = 0; j < 3; j++) {
          final vi = tris[3 * i + j];
          put(_vsx[vi], _vsy[vi], white.dx, white.dy, _vc[vi]);
        }
      }
    }

    var drawCalls = 0;
    if (o > 0) {
      final vertices = Vertices.raw(
        VertexMode.triangles,
        Float32List.sublistView(_positions, 0, 2 * o),
        textureCoordinates: Float32List.sublistView(_texCoords, 0, 2 * o),
        colors: Int32List.sublistView(_colors, 0, o),
      );
      canvas.drawVertices(
        vertices,
        BlendMode.modulate,
        Paint()..shader = atlas.shader,
      );
      vertices.dispose();
      drawCalls = 1;
    }

    drawCalls += _paintSelection(canvas, p, selectedAtom, selectedResidue);

    return RenderStats(
      spheres: visibleSpheres,
      cylinders: visibleCylinders,
      triangles: visibleTriangles,
      drawCalls: drawCalls,
      cpuMilliseconds: watch.elapsedMicroseconds / 1000,
    );
  }

  int _paintSelection(
    Canvas canvas,
    _Projector p,
    Atom? atom,
    Residue? residue,
  ) {
    Vector3? at;
    double radius = 1.6;
    if (atom != null) {
      at = atom.position;
      final i = scene.sphereAtoms.indexOf(atom);
      radius = i >= 0 ? scene.sphereRadii[i] : 0.5;
    } else if (residue != null) {
      at =
          (residue.atom('CA') ?? residue.atom('P'))?.position ?? residue.center;
    }
    if (at == null) return 0;
    p.project(at.x, at.y, at.z);
    if (p.depth < _nearPlane) return 0;
    canvas.drawCircle(
      Offset(p.sx, p.sy),
      radius * p.scale + 4,
      Paint()
        ..color = AppTheme.green
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5,
    );
    return 1;
  }

  /// The front-most atom or residue under [point], if any.
  PickResult? hitTest(Offset point, Size size, OrbitCamera camera) {
    final p = _Projector(camera, size);
    PickResult? best;
    var bestDepth = double.infinity;

    for (var i = 0; i < scene.sphereCount; i++) {
      p.project(
        scene.sphereCenters[3 * i],
        scene.sphereCenters[3 * i + 1],
        scene.sphereCenters[3 * i + 2],
      );
      if (p.depth < _nearPlane || p.depth >= bestDepth) continue;
      final r = scene.sphereRadii[i] * p.scale + 6;
      final dx = point.dx - p.sx, dy = point.dy - p.sy;
      if (dx * dx + dy * dy <= r * r) {
        bestDepth = p.depth;
        final atom = scene.sphereAtoms[i];
        best = PickResult(atom: atom, residue: atom.residue);
      }
    }

    for (var i = 0; i < scene.traceResidues.length; i++) {
      p.project(
        scene.tracePoints[3 * i],
        scene.tracePoints[3 * i + 1],
        scene.tracePoints[3 * i + 2],
      );
      // Prefer atoms drawn on top of the cartoon at a similar depth.
      if (p.depth < _nearPlane || p.depth + 1.5 >= bestDepth) continue;
      final r = math.max(10.0, 1.6 * p.scale);
      final dx = point.dx - p.sx, dy = point.dy - p.sy;
      if (dx * dx + dy * dy <= r * r) {
        bestDepth = p.depth;
        best = PickResult(residue: scene.traceResidues[i]);
      }
    }
    return best;
  }

  void _ensureFrameBuffers(
    int spheres,
    int cylinders,
    int vertices,
    int items,
  ) {
    if (_sx.length < spheres) {
      _sx = Float32List(spheres);
      _sy = Float32List(spheres);
      _sr = Float32List(spheres);
      _sd = Float32List(spheres);
    }
    if (_cd.length < cylinders) {
      _cq = Float32List(8 * cylinders);
      _cd = Float32List(cylinders);
    }
    if (_vx.length < vertices) {
      _vx = Float32List(vertices);
      _vy = Float32List(vertices);
      _vz = Float32List(vertices);
      _vsx = Float32List(vertices);
      _vsy = Float32List(vertices);
      _vc = Int32List(vertices);
    }
    if (_items.length < items) {
      _items = Int32List(items);
      _buckets = Uint16List(items);
      _order = Int32List(items);
    }
  }

  void _ensureOutputBuffers(int vertices) {
    if (_colors.length < vertices) {
      _positions = Float32List(2 * vertices);
      _texCoords = Float32List(2 * vertices);
      _colors = Int32List(vertices);
    }
  }

  static int _gray(int g) => (255 << 24) | (g << 16) | (g << 8) | g;

  /// [argb] scaled by [factor], plus white [highlight], keeping its alpha.
  static int _shade(int argb, double factor, double highlight) {
    final add = 255 * highlight;
    int channel(int shift) =>
        (((argb >> shift) & 0xFF) * factor + add).round().clamp(0, 255);
    final alpha = (argb >> 24) & 0xFF;
    return (alpha << 24) | (channel(16) << 16) | (channel(8) << 8) | channel(0);
  }
}

/// Camera transform, inlined for speed: molecule space → view space →
/// screen. Results are left in fields to avoid allocating per point.
class _Projector {
  final OrbitCamera camera;
  final double focal, cx, cy;
  late final double m00, m01, m02, m10, m11, m12, m20, m21, m22;
  late final double tx, ty, tz;

  double vx = 0, vy = 0, depth = 0, scale = 0, sx = 0, sy = 0;
  double nx = 0, ny = 0, nz = 0;

  _Projector(this.camera, Size size)
    : focal = math.min(size.width, size.height) * 0.9,
      cx = size.width / 2 + camera.pan.dx,
      cy = size.height / 2 + camera.pan.dy {
    final q = camera.orientation;
    final ex = q.rotated(Vector3(1, 0, 0));
    final ey = q.rotated(Vector3(0, 1, 0));
    final ez = q.rotated(Vector3(0, 0, 1));
    m00 = ex.x;
    m10 = ex.y;
    m20 = ex.z;
    m01 = ey.x;
    m11 = ey.y;
    m21 = ey.z;
    m02 = ez.x;
    m12 = ez.y;
    m22 = ez.z;
    tx = camera.target.x;
    ty = camera.target.y;
    tz = camera.target.z;
  }

  void project(double x, double y, double z) {
    final rx = x - tx, ry = y - ty, rz = z - tz;
    vx = m00 * rx + m01 * ry + m02 * rz;
    vy = m10 * rx + m11 * ry + m12 * rz;
    final vz = m20 * rx + m21 * ry + m22 * rz;
    depth = vz + camera.distance;
    scale = focal / math.max(0.1, depth);
    sx = cx + vx * scale;
    sy = cy + vy * scale;
  }

  double depthOf(Vector3 point) {
    project(point.x, point.y, point.z);
    return depth;
  }

  /// Rotates a direction into view space, leaving it in [nx], [ny], [nz].
  void rotate(double x, double y, double z) {
    nx = m00 * x + m01 * y + m02 * z;
    ny = m10 * x + m11 * y + m12 * z;
    nz = m20 * x + m21 * y + m22 * z;
  }

  double dot(Vector3 v) => nx * v.x + ny * v.y + nz * v.z;
}
