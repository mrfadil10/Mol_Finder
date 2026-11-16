import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../core/constants/app_theme.dart';

class SplashView extends StatefulWidget {
  final VoidCallback onSplashComplete;

  const SplashView({super.key, required this.onSplashComplete});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView> with TickerProviderStateMixin {
  late AnimationController _introController;
  late AnimationController _loopController;
  late Animation<double> _iconScale;
  late Animation<double> _eyebrowOpacity;
  late Animation<Offset> _eyebrowSlide;
  late Animation<double> _headlineOpacity;
  late Animation<Offset> _headlineSlide;
  late Animation<double> _subtitleOpacity;
  late Animation<Offset> _subtitleSlide;
  late Animation<double> _progressValue;
  Timer? _timer;

  @override
  void initState() {
    super.initState();

    // Staggered intro + progress bar over 2.2 seconds
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2100),
    );

    // Continuous molecular pulse / levitation loop
    _loopController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();

    _iconScale = Tween<double>(begin: 0.75, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.0, 0.45, curve: Curves.easeOutBack),
      ),
    );

    _eyebrowOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.18, 0.50, curve: Curves.easeOut),
      ),
    );
    _eyebrowSlide = Tween<Offset>(
      begin: const Offset(0, 0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.18, 0.50, curve: Curves.easeOutCubic),
      ),
    );

    _headlineOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.28, 0.62, curve: Curves.easeOut),
      ),
    );
    _headlineSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.28, 0.62, curve: Curves.easeOutCubic),
      ),
    );

    _subtitleOpacity = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.40, 0.75, curve: Curves.easeOut),
      ),
    );
    _subtitleSlide = Tween<Offset>(
      begin: const Offset(0, 0.25),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.40, 0.75, curve: Curves.easeOutCubic),
      ),
    );

    _progressValue = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(
        parent: _introController,
        curve: const Interval(0.10, 0.96, curve: Curves.easeInOut),
      ),
    );

    _introController.forward();

    // Subject VI.1 requirement: visible for at least 1-2 seconds
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        _loopController.stop();
        widget.onSplashComplete();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _introController.dispose();
    _loopController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bgDark,
      body: AnimatedBuilder(
        animation: Listenable.merge([_introController, _loopController]),
        builder: (context, _) {
          final loopPhase = _loopController.value * 2 * math.pi;
          final floatOffset = math.sin(loopPhase) * 6.0;
          final glowPulse = 0.5 + 0.5 * math.sin(loopPhase);

          return Stack(
            fit: StackFit.expand,
            children: [
              // Background pastel science artwork with subtle breathing zoom (Figma node 2:99)
              Positioned.fill(
                child: Transform.scale(
                  scale: 1.0 + 0.03 * math.sin(loopPhase * 0.5),
                  child: Opacity(
                    opacity: 0.20,
                    child: Image.asset(
                      'assets/pastel_science_artwork.png',
                      fit: BoxFit.cover,
                      color: AppTheme.bgDark,
                      colorBlendMode: BlendMode.difference,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
              ),

              // Floating ambient molecular particles
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(
                    painter: _AmbientMolecularParticlesPainter(
                      phase: _loopController.value,
                    ),
                  ),
                ),
              ),

              // Main content (Figma node 5:134)
              SafeArea(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Column(
                    children: [
                      const Spacer(flex: 3),

                      // Animated App icon container with glowing aura + floating levitation (Figma node 5:228)
                      Transform.translate(
                        offset: Offset(0, floatOffset),
                        child: ScaleTransition(
                          scale: _iconScale,
                          child: Container(
                            width: 108,
                            height: 108,
                            decoration: BoxDecoration(
                              color: AppTheme.cardPurple,
                              borderRadius: BorderRadius.circular(28),
                              border: Border.all(
                                color: AppTheme.primaryLavender.withValues(
                                  alpha: 0.18 + 0.22 * glowPulse,
                                ),
                                width: 1.2,
                              ),
                              boxShadow: [
                                BoxShadow(
                                  color: AppTheme.primaryLavender.withValues(
                                    alpha: 0.14 + 0.16 * glowPulse,
                                  ),
                                  blurRadius: 24 + 10 * glowPulse,
                                  spreadRadius: 2,
                                ),
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.28),
                                  blurRadius: 18.2,
                                  spreadRadius: 3,
                                  offset: const Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Center(
                              child: SizedBox(
                                width: 72,
                                height: 72,
                                child: CustomPaint(
                                  painter: _AnimatedSwiftyMarkPainter(
                                    introProgress: _introController.value,
                                    loopProgress: _loopController.value,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: 31),

                      // Eyebrow (Figma node 5:229)
                      FadeTransition(
                        opacity: _eyebrowOpacity,
                        child: SlideTransition(
                          position: _eyebrowSlide,
                          child: const Text(
                            'SWIFTY PROTEIN',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.toxicGreen,
                              letterSpacing: 0.6,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Headline (Figma node 5:230)
                      FadeTransition(
                        opacity: _headlineOpacity,
                        child: SlideTransition(
                          position: _headlineSlide,
                          child: const Text(
                            'Small molecules.\nBig discoveries.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 34,
                              fontWeight: FontWeight.w700,
                              color: AppTheme.textPrimary,
                              height: 1.35,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 20),

                      // Subtitle (Figma node 5:231)
                      FadeTransition(
                        opacity: _subtitleOpacity,
                        child: SlideTransition(
                          position: _subtitleSlide,
                          child: const Text(
                            'Explore the building blocks of life.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w400,
                              color: AppTheme.textSecondary,
                              height: 1.45,
                            ),
                          ),
                        ),
                      ),

                      const Spacer(flex: 4),

                      // Sleek animated progress bar before transitioning to Login
                      SizedBox(
                        width: 120,
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: _progressValue.value,
                            minHeight: 3,
                            backgroundColor: AppTheme.surfaceDark,
                            valueColor: const AlwaysStoppedAnimation<Color>(
                              AppTheme.primaryLavender,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Bottom label (Figma node 5:232)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 24),
                        child: Text(
                          'MOLECULAR EXPLORER',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w500,
                            color: AppTheme.textSecondary,
                            letterSpacing: 1.0,
                            height: 1.45,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// Renders the 4-atom S-shaped molecular mark with bond drawing and energy pulse animation.
class _AnimatedSwiftyMarkPainter extends CustomPainter {
  final double introProgress;
  final double loopProgress;

  _AnimatedSwiftyMarkPainter({
    required this.introProgress,
    required this.loopProgress,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    final p0 = Offset(w * 0.6797, h * 0.2109); // upper-right (mint)
    final p1 = Offset(w * 0.3359, h * 0.3594); // upper-left
    final p2 = Offset(w * 0.6641, h * 0.6406); // lower-right
    final p3 = Offset(w * 0.3203, h * 0.7891); // lower-left
    final points = [p0, p1, p2, p3];

    final bondDrawProgress = (introProgress / 0.55).clamp(0.0, 1.0);

    final bondPaint = Paint()
      ..color = const Color(0xFF00C853)
      ..strokeWidth = w * 0.095
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    // Draw bonds progressively across the 3 segments
    final totalSegments = 3;
    final scaledSeg = bondDrawProgress * totalSegments;
    for (int i = 0; i < totalSegments; i++) {
      final segT = (scaledSeg - i).clamp(0.0, 1.0);
      if (segT > 0) {
        final start = points[i];
        final end = Offset.lerp(points[i], points[i + 1], segT)!;
        canvas.drawLine(start, end, bondPaint);
      }
    }

    // Traveling energy electron pulse along the 3 bonds
    final pulsePos = (loopProgress * totalSegments) % totalSegments;
    final pulseIdx = pulsePos.floor();
    final pulseFrac = pulsePos - pulseIdx;
    final pulseOffset =
        Offset.lerp(points[pulseIdx], points[pulseIdx + 1], pulseFrac)!;

    final pulseGlowPaint = Paint()
      ..color = AppTheme.atomMint.withValues(alpha: 0.45)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    canvas.drawCircle(pulseOffset, w * 0.09, pulseGlowPaint);

    // Draw the 4 atoms with individual harmonic pulse
    final baseRadius = w * 0.1094;
    for (int i = 0; i < points.length; i++) {
      final atomIntro = ((introProgress - i * 0.08) / 0.35).clamp(0.0, 1.0);
      if (atomIntro <= 0) continue;

      final wave =
          math.sin((loopProgress * 2 * math.pi) - (i * math.pi * 0.45));
      final radius = baseRadius * atomIntro * (1.0 + 0.08 * wave);
      final isGreen = i % 2 == 0;
      final color = isGreen ? AppTheme.toxicGreen : AppTheme.primaryYellow;

      // Soft outer halo on active atom
      if (wave > 0.2) {
        final haloPaint = Paint()
          ..color = color.withValues(alpha: 0.25 * wave)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5);
        canvas.drawCircle(points[i], radius * 1.45, haloPaint);
      }

      final atomPaint = Paint()..color = color;
      canvas.drawCircle(points[i], radius, atomPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _AnimatedSwiftyMarkPainter oldDelegate) =>
      oldDelegate.introProgress != introProgress ||
      oldDelegate.loopProgress != loopProgress;
}

/// Subtle floating ambient molecular particles on the Launch screen background.
class _AmbientMolecularParticlesPainter extends CustomPainter {
  final double phase;

  _AmbientMolecularParticlesPainter({required this.phase});

  @override
  void paint(Canvas canvas, Size size) {
    final particles = <(double x, double y, double r, bool isMint)>[
      (0.18, 0.22, 3.0, false),
      (0.82, 0.26, 2.5, true),
      (0.14, 0.58, 2.2, true),
      (0.86, 0.64, 3.2, false),
      (0.28, 0.78, 2.0, false),
      (0.74, 0.80, 2.6, true),
    ];

    for (int i = 0; i < particles.length; i++) {
      final (px, py, r, isMint) = particles[i];
      final angle = (phase * 2 * math.pi) + i * 1.1;
      final dx = size.width * px + math.cos(angle) * 8;
      final dy = size.height * py + math.sin(angle) * 10;
      final alpha = 0.12 + 0.12 * (0.5 + 0.5 * math.sin(angle));

      final paint = Paint()
        ..color = (isMint ? AppTheme.atomMint : AppTheme.primaryLavender)
            .withValues(alpha: alpha);
      canvas.drawCircle(Offset(dx, dy), r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _AmbientMolecularParticlesPainter oldDelegate) =>
      oldDelegate.phase != phase;
}
