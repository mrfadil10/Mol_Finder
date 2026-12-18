import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

class SplashView extends StatefulWidget {
  final VoidCallback onSplashComplete;

  const SplashView({super.key, required this.onSplashComplete});

  @override
  State<SplashView> createState() => _SplashViewState();
}

class _SplashViewState extends State<SplashView>
    with SingleTickerProviderStateMixin {
  late AnimationController _animController;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 4),
    )..repeat();

    // Keep the splash up long enough to be seen
    _timer = Timer(const Duration(milliseconds: 2200), () {
      if (mounted) {
        widget.onSplashComplete();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _animController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0E14),
      body: Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            // Animated Molecule Orb
            AnimatedBuilder(
              animation: _animController,
              builder: (context, child) {
                return CustomPaint(
                  size: const Size(140, 140),
                  painter: _SplashOrbPainter(progress: _animController.value),
                );
              },
            ),
            const SizedBox(height: 36),
            const Text(
              'Mol Finder',
              style: TextStyle(
                fontSize: 32,
                fontWeight: FontWeight.bold,
                color: Colors.white,
                letterSpacing: 2,
              ),
            ),
            const SizedBox(height: 10),
            const Text(
              '3D Molecular Visualization & RCSB Browser',
              style: TextStyle(
                fontSize: 14,
                color: Color(0xFF00ADB5),
                letterSpacing: 0.5,
              ),
            ),
            const SizedBox(height: 48),
            // Sleek loading progress bar
            SizedBox(
              width: size.width * 0.45,
              child: const LinearProgressIndicator(
                backgroundColor: Color(0xFF1E2836),
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF00ADB5)),
                minHeight: 3,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Loading ligands...',
              style: TextStyle(fontSize: 12, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }
}

class _SplashOrbPainter extends CustomPainter {
  final double progress;

  _SplashOrbPainter({required this.progress});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width * 0.35;

    // Glowing core
    final coreGradient = RadialGradient(
      colors: [
        const Color(0xFF00FFF5),
        const Color(0xFF00ADB5),
        Colors.transparent,
      ],
      stops: const [0.0, 0.5, 1.0],
    );

    final corePaint = Paint()
      ..shader = coreGradient.createShader(
        Rect.fromCircle(center: center, radius: radius * 0.9),
      );
    canvas.drawCircle(center, radius * 0.9, corePaint);

    // Orbital ring 1
    final ringPaint1 = Paint()
      ..color = const Color(0xFF00ADB5).withValues(alpha: 0.6)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(progress * 2 * math.pi);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2.2,
        height: radius * 0.9,
      ),
      ringPaint1,
    );
    // Electron 1
    final electronPaint1 = Paint()..color = const Color(0xFF00FFF5);
    final e1X = radius * 1.1 * math.cos(progress * 2 * math.pi);
    final e1Y = radius * 0.45 * math.sin(progress * 2 * math.pi);
    canvas.drawCircle(Offset(e1X, e1Y), 5.0, electronPaint1);
    canvas.restore();

    // Orbital ring 2 (angled)
    final ringPaint2 = Paint()
      ..color = Colors.tealAccent.withValues(alpha: 0.5)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(-progress * 2 * math.pi + math.pi / 3);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset.zero,
        width: radius * 2.2,
        height: radius * 0.9,
      ),
      ringPaint2,
    );
    // Electron 2
    final electronPaint2 = Paint()..color = Colors.white;
    final e2X = radius * 1.1 * math.cos(-progress * 2 * math.pi);
    final e2Y = radius * 0.45 * math.sin(-progress * 2 * math.pi);
    canvas.drawCircle(Offset(e2X, e2Y), 4.5, electronPaint2);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _SplashOrbPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
