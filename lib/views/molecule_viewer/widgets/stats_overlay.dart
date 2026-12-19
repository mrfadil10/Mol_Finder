import 'package:swifty_protein/core/constants/app_theme.dart';

import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import '../viewer_controller.dart';

/// Frame timings and what was drawn, plus a switch between the batched
/// renderer and the original per-atom painter to compare them live.
class StatsOverlay extends StatefulWidget {
  final ViewerController controller;

  const StatsOverlay({super.key, required this.controller});

  @override
  State<StatsOverlay> createState() => _StatsOverlayState();
}

class _StatsOverlayState extends State<StatsOverlay> {
  final _build = <double>[];
  final _raster = <double>[];
  Timer? _refresh;

  @override
  void initState() {
    super.initState();
    SchedulerBinding.instance.addTimingsCallback(_onTimings);
    _refresh = Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => setState(() {}),
    );
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onTimings);
    _refresh?.cancel();
    super.dispose();
  }

  void _onTimings(List<FrameTiming> timings) {
    for (final t in timings) {
      _build.add(t.buildDuration.inMicroseconds / 1000);
      _raster.add(t.rasterDuration.inMicroseconds / 1000);
    }
    const keep = 60;
    if (_build.length > keep) _build.removeRange(0, _build.length - keep);
    if (_raster.length > keep) _raster.removeRange(0, _raster.length - keep);
  }

  static double _average(List<double> v) =>
      v.isEmpty ? 0 : v.reduce((a, b) => a + b) / v.length;

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final stats = c.lastStats;
    final build = _average(_build), raster = _average(_raster);
    String n(int v) => v.toString().replaceAllMapped(
      RegExp(r'(\d)(?=(\d{3})+$)'),
      (m) => '${m[1]},',
    );

    final lines = [
      'Frame prep (CPU) ${stats.cpuMilliseconds.toStringAsFixed(1)} ms',
      if (_build.isNotEmpty) ...[
        'UI thread ${build.toStringAsFixed(1)} ms',
        'Raster ${raster.toStringAsFixed(1)} ms',
      ],
      'Draw calls ${n(stats.drawCalls)}',
      'Atoms ${n(stats.spheres)} · bonds ${n(stats.cylinders)}',
      if (stats.triangles > 0) 'Ribbon triangles ${n(stats.triangles)}',
    ];

    return Material(
      color: Colors.black.withValues(alpha: 0.72),
      borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontSize: 11.5,
            color: Colors.white,
            fontFeatures: [FontFeature.tabularFigures()],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final line in lines) Text(line),
              const SizedBox(height: 4),
              DropdownButton<RendererMode>(
                value: c.rendererMode,
                isDense: true,
                dropdownColor: Colors.grey.shade900,
                underline: const SizedBox.shrink(),
                style: const TextStyle(fontSize: 12, color: AppTheme.green),
                items: [
                  for (final m in RendererMode.values)
                    DropdownMenuItem(value: m, child: Text(m.label)),
                ],
                onChanged: (m) {
                  if (m != null) c.renderer = m;
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}
