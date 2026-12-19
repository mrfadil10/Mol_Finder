import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:share_plus/share_plus.dart';

import '../../models/molecule.dart';

class ShareService {
  /// Captures a screenshot from a [GlobalKey] attached to a [RepaintBoundary],
  /// saves it as a PNG file, and opens the native platform Share Sheet.
  static Future<bool> captureAndShare(
    GlobalKey boundaryKey, {
    required Molecule molecule,
    String? link,
    Rect? sharePositionOrigin,
  }) async {
    try {
      final boundary =
          boundaryKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      if (boundary == null) return false;

      // Render at 3.0 pixel ratio for crisp high-resolution export
      final image = await boundary.toImage(pixelRatio: 3.0);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      if (byteData == null) return false;

      final pngBytes = byteData.buffer.asUint8List();

      // Share text with the ligand details
      final formulaStr = molecule.formula.isNotEmpty
          ? molecule.formula
          : 'Unknown';
      final nameStr = molecule.name.isNotEmpty ? molecule.name : molecule.id;
      final kind = molecule.kind == MoleculeKind.structure
          ? 'PDB entry'
          : 'Ligand';
      final message =
          'Mol Finder: $kind ${molecule.id}\n'
          'Name: $nameStr\n'
          '${molecule.formula.isNotEmpty ? 'Formula: $formulaStr\n' : ''}'
          'Atoms: ${molecule.atoms.length} | Bonds: ${molecule.bonds.length}\n'
          '${link == null ? '' : 'Open this view: $link\n'}'
          'Visualized via RCSB Protein Data Bank';

      await SharePlus.instance.share(
        ShareParams(
          files: [
            XFile.fromData(
              pngBytes,
              mimeType: 'image/png',
              name: '${molecule.id}.png',
            ),
          ],
          text: message,
          subject: '$kind ${molecule.id} - Mol Finder',
          sharePositionOrigin: sharePositionOrigin,
          // Browsers without the Web Share API download the PNG instead.
          fileNameOverrides: ['${molecule.id}.png'],
        ),
      );
      return true;
    } catch (e) {
      debugPrint('Error sharing molecule: $e');
      return false;
    }
  }
}
