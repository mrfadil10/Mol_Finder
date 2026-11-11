import 'package:flutter/material.dart';

class AppTheme {
  AppTheme._();

  // Figma Design System Tokens
  static const Color bgDark = Color(0xFF0D1019);
  static const Color surfaceDark = Color(0xFF171D2B);
  static const Color cardPurple = Color(0xFF222138);
  static const Color borderDark = Color(0xFF2A3245);
  static const Color modalBg = Color(0xFF1B2131);
  static const Color modalBorder = Color(0xFF333B50);

  static const Color primaryLavender = Color(0xFFB9A2FF);
  static const Color secondaryLavender = Color(0xFFCBB9FF);
  static const Color atomMint = Color(0xFF63E6DA);
  static const Color textPrimary = Color(0xFFF4F2FC);
  static const Color textSecondary = Color(0xFFA2ACC1);

  static const Color errorBadgeBg = Color(0xFF3C2833);
  static const Color errorPink = Color(0xFFFFADB9);

  // Legacy aliases kept for compatibility with 3D viewer / other screens
  static const Color primaryTeal = primaryLavender;
  static const Color accentCyan = atomMint;
  static const Color darkBg = bgDark;
  static const Color darkSurface = surfaceDark;
  static const Color darkCard = cardPurple;

  static ThemeData get darkTheme {
    return ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: bgDark,
      primaryColor: primaryLavender,
      colorScheme: const ColorScheme.dark(
        primary: primaryLavender,
        secondary: atomMint,
        surface: surfaceDark,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: bgDark,
        elevation: 0,
        centerTitle: false,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 20,
          fontWeight: FontWeight.bold,
        ),
      ),
      cardTheme: CardThemeData(
        color: surfaceDark,
        elevation: 0,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: surfaceDark,
        hintStyle: const TextStyle(
          color: textSecondary,
          fontSize: 13.5,
          fontWeight: FontWeight.w400,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderDark, width: 1),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: borderDark, width: 1),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: primaryLavender, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: errorPink, width: 1),
        ),
        focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: errorPink, width: 1.5),
        ),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: primaryLavender,
          foregroundColor: bgDark,
          elevation: 0,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }

  static ThemeData get lightTheme => darkTheme;
}

/// Renders the exact Swifty Protein 4-atom S-shaped molecular mark from Figma.
class SwiftyProteinLogoMark extends StatelessWidget {
  final double size;

  const SwiftyProteinLogoMark({super.key, this.size = 32});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _SwiftyProteinMarkPainter(),
      ),
    );
  }
}

class _SwiftyProteinMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final upperRight = Offset(w * 0.6797, h * 0.2109);
    final upperLeft = Offset(w * 0.3359, h * 0.3594);
    final lowerRight = Offset(w * 0.6641, h * 0.6406);
    final lowerLeft = Offset(w * 0.3203, h * 0.7891);

    final bondPaint = Paint()
      ..color = const Color(0xFF917CE8)
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final bondPath = Path()
      ..moveTo(upperRight.dx, upperRight.dy)
      ..lineTo(upperLeft.dx, upperLeft.dy)
      ..lineTo(lowerRight.dx, lowerRight.dy)
      ..lineTo(lowerLeft.dx, lowerLeft.dy);

    canvas.drawPath(bondPath, bondPaint);

    final atomRadius = w * 0.1094;
    final lavenderAtomPaint = Paint()..color = AppTheme.primaryLavender;
    final mintAtomPaint = Paint()..color = AppTheme.atomMint;

    canvas.drawCircle(upperRight, atomRadius, mintAtomPaint);
    canvas.drawCircle(upperLeft, atomRadius, lavenderAtomPaint);
    canvas.drawCircle(lowerRight, atomRadius, lavenderAtomPaint);
    canvas.drawCircle(lowerLeft, atomRadius, lavenderAtomPaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Reusable Figma-styled modal dialog matching frames 09, 10, 11, 12, 13.
class SwiftyErrorDialog extends StatelessWidget {
  final String eyebrow;
  final String title;
  final String message;
  final String primaryButtonLabel;
  final VoidCallback onPrimaryPressed;
  final String? secondaryButtonLabel;
  final VoidCallback? onSecondaryPressed;

  const SwiftyErrorDialog({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.message,
    required this.primaryButtonLabel,
    required this.onPrimaryPressed,
    this.secondaryButtonLabel,
    this.onSecondaryPressed,
  });

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24),
      child: Container(
        width: 345,
        padding: const EdgeInsets.all(23),
        decoration: BoxDecoration(
          color: AppTheme.modalBg,
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: AppTheme.modalBorder, width: 1),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppTheme.errorBadgeBg,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Center(
                    child: Icon(
                      Icons.warning_amber_rounded,
                      color: AppTheme.errorPink,
                      size: 24,
                    ),
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    eyebrow.toUpperCase(),
                    style: const TextStyle(
                      color: AppTheme.errorPink,
                      fontSize: 9,
                      fontWeight: FontWeight.w600,
                      letterSpacing: 0.8,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),
            Text(
              title,
              style: const TextStyle(
                color: AppTheme.textPrimary,
                fontSize: 21,
                fontWeight: FontWeight.w600,
                height: 1.3,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: const TextStyle(
                color: AppTheme.textSecondary,
                fontSize: 13,
                fontWeight: FontWeight.w400,
                height: 1.45,
              ),
            ),
            const SizedBox(height: 28),
            SizedBox(
              width: double.infinity,
              height: 48,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.primaryLavender,
                  foregroundColor: AppTheme.bgDark,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                  ),
                  elevation: 0,
                ),
                onPressed: onPrimaryPressed,
                child: Text(
                  primaryButtonLabel,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: AppTheme.bgDark,
                  ),
                ),
              ),
            ),
            if (secondaryButtonLabel != null && onSecondaryPressed != null) ...[
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                height: 40,
                child: TextButton(
                  style: TextButton.styleFrom(
                    foregroundColor: AppTheme.secondaryLavender,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onSecondaryPressed,
                  child: Text(
                    secondaryButtonLabel!,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.secondaryLavender,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
