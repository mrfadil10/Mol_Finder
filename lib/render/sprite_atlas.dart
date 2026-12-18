import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:vector_math/vector_math_64.dart' show Matrix4;

/// One texture holding a lit sphere per palette color, a shaded cylinder
/// and a white patch. The renderer draws every atom, bond and ribbon
/// triangle as textured triangles that sample this image, so a whole frame
/// is one draw call.
///
/// The cells are drawn once by a fragment shader (`shaders/impostor.frag`)
/// that ray-casts a sphere per pixel. If shaders are unavailable, gradients
/// drawn on the CPU stand in.
class SpriteAtlas {
  static const double cellSize = 128;
  static const double margin = 3;
  static const int columns = 8;

  final ui.Image image;
  final int sphereCount;
  final bool usedShader;
  late final ui.ImageShader shader = ui.ImageShader(
    image,
    ui.TileMode.clamp,
    ui.TileMode.clamp,
    Matrix4.identity().storage,
    filterQuality: ui.FilterQuality.medium,
  );

  SpriteAtlas._(this.image, this.sphereCount, this.usedShader);

  /// Ratio of a sprite quad's half-size to the sphere radius it shows,
  /// because the sphere is drawn inside the cell's transparent margin.
  static const double spriteScale = (cellSize / 2) / (cellSize / 2 - margin);

  static Rect _cell(int index) {
    final col = index % columns, row = index ~/ columns;
    return Rect.fromLTWH(col * cellSize, row * cellSize, cellSize, cellSize);
  }

  Rect sphereCell(int i) => _cell(i);
  Rect get cylinderCell => _cell(sphereCount);
  Offset get whiteTexel => _cell(sphereCount + 1).center;

  void dispose() => image.dispose();

  static ui.FragmentProgram? _program;
  static bool _programFailed = false;

  static Future<ui.FragmentProgram?> _loadProgram() async {
    if (_program != null || _programFailed) return _program;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/impostor.frag');
    } catch (e) {
      _programFailed = true;
      debugPrint('Sphere shader unavailable, using gradients: $e');
    }
    return _program;
  }

  static Future<SpriteAtlas> build(List<Color> palette) async {
    final program = await _loadProgram();
    final cells = palette.length + 2;
    final rows = (cells + columns - 1) ~/ columns;
    final width = (columns * cellSize).toInt();
    final height = (rows * cellSize).toInt();

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);

    void drawCell(int index, int mode, Color color) {
      final rect = _cell(index);
      if (program != null) {
        // A fresh shader per cell: uniforms are captured per draw.
        final shader = program.fragmentShader()
          ..setFloat(0, rect.left)
          ..setFloat(1, rect.top)
          ..setFloat(2, cellSize)
          ..setFloat(3, margin)
          ..setFloat(4, color.r)
          ..setFloat(5, color.g)
          ..setFloat(6, color.b)
          ..setFloat(7, color.a)
          ..setFloat(8, mode.toDouble());
        canvas.drawRect(rect, Paint()..shader = shader);
      } else {
        _drawFallback(canvas, rect, mode, color);
      }
    }

    for (var i = 0; i < palette.length; i++) {
      drawCell(i, 0, palette[i]);
    }
    drawCell(palette.length, 1, const Color(0xFFFFFFFF));
    drawCell(palette.length + 1, 2, const Color(0xFFFFFFFF));

    final picture = recorder.endRecording();
    final image = await picture.toImage(width, height);
    picture.dispose();
    return SpriteAtlas._(image, palette.length, program != null);
  }

  static void _drawFallback(Canvas canvas, Rect rect, int mode, Color color) {
    final inner = rect.deflate(margin);
    switch (mode) {
      case 0:
        final paint = Paint()
          ..shader = RadialGradient(
            center: const Alignment(-0.4, -0.5),
            radius: 1.0,
            colors: [
              Color.lerp(color, const Color(0xFFFFFFFF), 0.6)!,
              color,
              Color.lerp(color, const Color(0xFF000000), 0.6)!,
            ],
            stops: const [0.0, 0.4, 1.0],
          ).createShader(inner);
        canvas.drawCircle(inner.center, inner.width / 2, paint);
      case 1:
        final paint = Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFFFFF), Color(0xFFBDBDBD), Color(0xFF4A4A4A)],
            stops: [0.1, 0.45, 1.0],
          ).createShader(inner);
        canvas.drawRect(
          Rect.fromLTRB(rect.left, inner.top, rect.right, inner.bottom),
          paint,
        );
      default:
        canvas.drawRect(rect, Paint()..color = const Color(0xFFFFFFFF));
    }
  }
}
