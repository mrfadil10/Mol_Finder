import 'package:flutter/material.dart';

/// Mol Finder's look: a near-black lab ground with a green tint, yellow
/// for actions and green for whatever is selected or live.
///
/// Atom (CPK) and interaction colours are data, not theme: they live in
/// `cpk_colors.dart` and the painters and do not change with it.
class AppTheme {
  AppTheme._();

  // Accents.
  static const Color yellow = Color(0xFFF5C518);
  static const Color onYellow = Color(0xFF151200);
  static const Color green = Color(0xFF6FCF5C);
  static const Color onGreen = Color(0xFF0B0F0A);

  // Ground, from deepest to most raised.
  static const Color sunken = Color(0xFF070A06);
  static const Color background = Color(0xFF0B0F0A);
  static const Color surface = Color(0xFF121A11);
  static const Color raised = Color(0xFF18231A);

  // Lines.
  static const Color divider = Color(0xFF1C2918);
  static const Color border = Color(0xFF26351F);
  static const Color borderStrong = Color(0xFF33452C);

  // Text.
  static const Color text = Color(0xFFEEF0E2);
  static const Color textSoft = Color(0xFFB5BFAA);
  static const Color textMuted = Color(0xFF939F89);

  static ThemeData get darkTheme {
    const scheme = ColorScheme.dark(
      primary: yellow,
      onPrimary: onYellow,
      secondary: green,
      onSecondary: onGreen,
      tertiary: green,
      surface: surface,
      onSurface: text,
      onSurfaceVariant: textSoft,
      surfaceContainerLowest: sunken,
      surfaceContainerLow: background,
      surfaceContainer: surface,
      surfaceContainerHigh: raised,
      surfaceContainerHighest: raised,
      outline: borderStrong,
      outlineVariant: border,
      error: Color(0xFFFF6B5E),
    );
    final radius = BorderRadius.circular(8);
    return ThemeData(
      brightness: Brightness.dark,
      colorScheme: scheme,
      scaffoldBackgroundColor: background,
      canvasColor: background,
      primaryColor: yellow,
      dividerColor: divider,
      dividerTheme: const DividerThemeData(color: divider, thickness: 1),
      appBarTheme: const AppBarTheme(
        backgroundColor: background,
        foregroundColor: text,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: text,
          fontSize: 20,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: surface,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: border),
        ),
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        backgroundColor: surface,
        surfaceTintColor: Colors.transparent,
        dragHandleColor: Color(0xFF46573F),
        showDragHandle: true,
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: raised,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(
          borderRadius: radius,
          side: const BorderSide(color: border),
        ),
      ),
      chipTheme: ChipThemeData(
        backgroundColor: Colors.transparent,
        selectedColor: green,
        side: const BorderSide(color: borderStrong),
        labelStyle: const TextStyle(color: textSoft),
        secondaryLabelStyle: const TextStyle(color: onGreen),
        checkmarkColor: onGreen,
        shape: RoundedRectangleBorder(borderRadius: radius),
      ),
      segmentedButtonTheme: SegmentedButtonThemeData(
        style: ButtonStyle(
          backgroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? green : null,
          ),
          foregroundColor: WidgetStateProperty.resolveWith(
            (s) => s.contains(WidgetState.selected) ? onGreen : textSoft,
          ),
          side: const WidgetStatePropertyAll(BorderSide(color: borderStrong)),
        ),
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? onGreen : textMuted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? green : sunken,
        ),
        trackOutlineColor: const WidgetStatePropertyAll(borderStrong),
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: yellow,
        linearTrackColor: border,
      ),
      snackBarTheme: const SnackBarThemeData(
        backgroundColor: raised,
        contentTextStyle: TextStyle(color: text),
        actionTextColor: yellow,
        behavior: SnackBarBehavior.floating,
      ),
      textSelectionTheme: TextSelectionThemeData(
        cursorColor: yellow,
        selectionColor: yellow.withValues(alpha: 0.3),
        selectionHandleColor: yellow,
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: false,
        hintStyle: const TextStyle(color: Color(0xFF808C77)),
        border: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: borderStrong),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: borderStrong),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: radius,
          borderSide: const BorderSide(color: yellow, width: 1.5),
        ),
        prefixIconColor: textMuted,
        suffixIconColor: textMuted,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: yellow,
          foregroundColor: onYellow,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: radius),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: yellow,
          foregroundColor: onYellow,
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: yellow,
          side: const BorderSide(color: yellow, width: 1.5),
          shape: RoundedRectangleBorder(borderRadius: radius),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: yellow),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: yellow,
        foregroundColor: onYellow,
      ),
    );
  }

  /// Kept for completeness; the app runs in [ThemeMode.dark]. Yellow is
  /// unreadable on white, so the light accents are darker shades.
  static ThemeData get lightTheme {
    const olive = Color(0xFF2F6B23);
    const amber = Color(0xFF8A6A00);
    return ThemeData(
      brightness: Brightness.light,
      scaffoldBackgroundColor: const Color(0xFFF6F7F0),
      primaryColor: olive,
      colorScheme: const ColorScheme.light(
        primary: olive,
        secondary: amber,
        surface: Colors.white,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Color(0xFFF6F7F0),
        foregroundColor: Color(0xFF151A12),
        elevation: 0,
        centerTitle: false,
      ),
      cardTheme: CardThemeData(
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: const BorderSide(color: Color(0xFFDDE2D3)),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: olive,
          foregroundColor: Colors.white,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
    );
  }
}
