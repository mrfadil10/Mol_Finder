import 'package:flutter/material.dart';

/// Standard CPK (Corey-Pauling-Koltun) coloring and atomic properties.
class CpkColors {
  CpkColors._();

  static const Map<String, Color> _colors = {
    'H': Color(0xFFFFFFFF), // White
    'C': Color(
      0xFF8E959E,
    ), // Gray: CPK's black would vanish on the dark background
    'N': Color(0xFF2196F3), // Blue
    'O': Color(0xFFF44336), // Red
    'F': Color(0xFF90E0EF), // Pale Cyan / Green
    'CL': Color(0xFF4CAF50), // Green
    'BR': Color(0xFF8B0000), // Dark Red / Brown
    'I': Color(0xFF4B0082), // Dark Violet
    'HE': Color(0xFFD9FFFF), // Cyan
    'NE': Color(0xFFB3E3F5),
    'AR': Color(0xFF80D1E3),
    'KR': Color(0xFF5CB8D1),
    'XE': Color(0xFF429EB0),
    'P': Color(0xFFFF9800), // Orange
    'S': Color(0xFFFFEB3B), // Yellow
    'B': Color(0xFFFFB5B5), // Salmon / Peach
    'LI': Color(0xFF7000FF), // Violet
    'NA': Color(0xFFAB5CF2), // Blue-violet
    'K': Color(0xFF8F40D4), // Deep violet
    'RB': Color(0xFF3F007D),
    'CS': Color(0xFF57178F),
    'BE': Color(0xFFC2FF00),
    'MG': Color(0xFF8AFF00), // Forest green
    'CA': Color(0xFF3DFF00), // Darker green
    'SR': Color(0xFF00FF00),
    'BA': Color(0xFF00C900),
    'RA': Color(0xFF007D00),
    'TI': Color(0xFF999999), // Gray
    'FE': Color(0xFFE06633), // Rust orange
    'CU': Color(0xFFC88033), // Copper
    'ZN': Color(0xFF7D80B0), // Slate blue
    'AG': Color(0xFFC0C0C0), // Silver
    'AU': Color(0xFFFFD123), // Gold
    'HG': Color(0xFFB8B8D0),
    'PB': Color(0xFF575961),
    'AL': Color(0xFFBFA6A6),
    'SI': Color(0xFFF0C8A0),
  };

  /// Van der Waals radii in Angstroms (Å)
  static const Map<String, double> _vdwRadii = {
    'H': 1.20,
    'HE': 1.40,
    'C': 1.70,
    'N': 1.55,
    'O': 1.52,
    'F': 1.47,
    'NE': 1.54,
    'NA': 2.27,
    'MG': 1.73,
    'AL': 1.84,
    'SI': 2.10,
    'P': 1.80,
    'S': 1.80,
    'CL': 1.75,
    'AR': 1.88,
    'K': 2.75,
    'CA': 2.31,
    'FE': 1.80,
    'CU': 1.40,
    'ZN': 1.39,
    'BR': 1.85,
    'I': 1.98,
  };

  /// Returns CPK Color for given element symbol (case-insensitive).
  static Color getColor(String symbol) {
    final clean = symbol.trim().toUpperCase();
    return _colors[clean] ??
        const Color(0xFFFF1493); // Pink fallback for unknown
  }

  /// Returns Van der Waals radius in Angstroms (default 1.5 Å if unknown).
  static double getVdwRadius(String symbol) {
    final clean = symbol.trim().toUpperCase();
    return _vdwRadii[clean] ?? 1.50;
  }

  /// Full element name for display tooltips.
  static String getElementName(String symbol) {
    final clean = symbol.trim().toUpperCase();
    const names = {
      'H': 'Hydrogen',
      'C': 'Carbon',
      'N': 'Nitrogen',
      'O': 'Oxygen',
      'F': 'Fluorine',
      'CL': 'Chlorine',
      'BR': 'Bromine',
      'I': 'Iodine',
      'P': 'Phosphorus',
      'S': 'Sulfur',
      'FE': 'Iron',
      'CU': 'Copper',
      'ZN': 'Zinc',
      'MG': 'Magnesium',
      'CA': 'Calcium',
      'NA': 'Sodium',
      'K': 'Potassium',
    };
    return names[clean] ?? clean;
  }
}
