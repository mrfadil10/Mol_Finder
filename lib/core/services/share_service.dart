import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import '../../models/molecule.dart';

class ShareService {
  /// Captures a screenshot from a [GlobalKey] attached to a [RepaintBoundary],
  /// saves it as a PNG or JPEG file, and opens the native platform Share Sheet.
  static Future<bool> captureAndShare(
    GlobalKey boundaryKey, {
    required Molecule molecule,
    bool isJpeg = false,
    Rect? sharePositionOrigin,
  }) async {
    try {
      final boundary =
          boundaryKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return false;

      // Render at 3.0 pixel ratio for crisp high-resolution export
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return false;

      final imageBytes = byteData.buffer.asUint8List();

      final tempDir = await getTemporaryDirectory();
      final shareDir = Directory('${tempDir.path}/shares');
      if (!await shareDir.exists()) {
        await shareDir.create(recursive: true);
      }

      final ext = isJpeg ? 'jpg' : 'png';
      final mime = isJpeg ? 'image/jpeg' : 'image/png';
      final file = File('${shareDir.path}/ligand_${molecule.id}.$ext');
      await file.writeAsBytes(imageBytes);

      // Custom message with ligand details (Bonus VII.5)
      final formulaStr = molecule.formula.isNotEmpty ? molecule.formula : 'Unknown';
      final nameStr = molecule.name.isNotEmpty ? molecule.name : molecule.id;
      final message = 'Swifty Protein: Ligand ${molecule.id}\n'
          'Name: $nameStr\n'
          'Formula: $formulaStr\n'
          'Atoms: ${molecule.atoms.length} | Bonds: ${molecule.bonds.length}\n'
          'Visualized via RCSB Protein Data Bank';

      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(file.path, mimeType: mime, name: '${molecule.id}.$ext')],
          text: message,
          subject: 'Ligand ${molecule.id} - Swifty Protein',
          sharePositionOrigin: sharePositionOrigin,
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Error sharing molecule: $e');
      return false;
    }
  }
}
