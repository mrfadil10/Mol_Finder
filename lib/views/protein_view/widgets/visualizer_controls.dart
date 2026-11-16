import 'package:flutter/material.dart';
import '../../../core/constants/app_theme.dart';
import '../render/projection.dart';

class VisualizerControls extends StatelessWidget {
  final VisualizationMode currentMode;
  final ValueChanged<VisualizationMode> onModeChanged;
  final bool showLabels;
  final ValueChanged<bool> onToggleLabels;
  final bool highlightSameElement;
  final ValueChanged<bool> onToggleHighlight;
  final bool isMeasuring;
  final ValueChanged<bool> onToggleMeasure;
  final bool isAutoRotating;
  final ValueChanged<bool> onToggleAutoRotate;
  final VoidCallback onResetCamera;

  const VisualizerControls({
    super.key,
    required this.currentMode,
    required this.onModeChanged,
    required this.showLabels,
    required this.onToggleLabels,
    required this.highlightSameElement,
    required this.onToggleHighlight,
    this.isMeasuring = false,
    required this.onToggleMeasure,
    this.isAutoRotating = false,
    required this.onToggleAutoRotate,
    required this.onResetCamera,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      margin: const EdgeInsets.fromLTRB(14, 0, 14, 16),
      decoration: BoxDecoration(
        color: AppTheme.surfaceDark.withValues(alpha: 0.94),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppTheme.borderDark, width: 1),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.35),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Segmented button for 3D visualization modes (Bonus VII.1)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: SegmentedButton<VisualizationMode>(
              style: SegmentedButton.styleFrom(
                backgroundColor: AppTheme.bgDark,
                selectedBackgroundColor: AppTheme.primaryLavender,
                foregroundColor: AppTheme.textSecondary,
                selectedForegroundColor: AppTheme.bgDark,
                side: const BorderSide(color: AppTheme.borderDark, width: 1),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              segments: const [
                ButtonSegment(
                  value: VisualizationMode.ballAndStick,
                  label: Text('Ball & Stick', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.blur_circular, size: 15),
                ),
                ButtonSegment(
                  value: VisualizationMode.spaceFilling,
                  label: Text('Space-Fill', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.bubble_chart, size: 15),
                ),
                ButtonSegment(
                  value: VisualizationMode.stick,
                  label: Text('Stick', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.share, size: 15),
                ),
                ButtonSegment(
                  value: VisualizationMode.wireframe,
                  label: Text('Wireframe', style: TextStyle(fontSize: 11)),
                  icon: Icon(Icons.polyline, size: 15),
                ),
              ],
              selected: {currentMode},
              onSelectionChanged: (selected) {
                if (selected.isNotEmpty) {
                  onModeChanged(selected.first);
                }
              },
            ),
          ),
          const SizedBox(height: 8),

          // Tools: Labels, Highlight, Measure, Turntable, Reset (Bonus VII.3 & VII.5)
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                FilterChip(
                  backgroundColor: AppTheme.bgDark,
                  selectedColor: AppTheme.toxicGreen.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: showLabels ? AppTheme.toxicGreen : AppTheme.borderDark,
                  ),
                  label: const Text('Labels', style: TextStyle(fontSize: 11)),
                  selected: showLabels,
                  onSelected: onToggleLabels,
                  avatar: Icon(
                    showLabels ? Icons.label : Icons.label_outline,
                    size: 14,
                    color: showLabels ? AppTheme.toxicGreen : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  backgroundColor: AppTheme.bgDark,
                  selectedColor: AppTheme.primaryYellow.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: highlightSameElement ? AppTheme.primaryYellow : AppTheme.borderDark,
                  ),
                  label: const Text('Highlight Same', style: TextStyle(fontSize: 11)),
                  selected: highlightSameElement,
                  onSelected: onToggleHighlight,
                  avatar: Icon(
                    highlightSameElement ? Icons.auto_awesome : Icons.auto_awesome_outlined,
                    size: 14,
                    color: highlightSameElement ? AppTheme.primaryYellow : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  backgroundColor: AppTheme.bgDark,
                  selectedColor: AppTheme.toxicGreen.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: isMeasuring ? AppTheme.toxicGreen : AppTheme.borderDark,
                  ),
                  label: const Text('Measure', style: TextStyle(fontSize: 11)),
                  selected: isMeasuring,
                  onSelected: onToggleMeasure,
                  avatar: Icon(
                    Icons.straighten,
                    size: 14,
                    color: isMeasuring ? AppTheme.toxicGreen : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                FilterChip(
                  backgroundColor: AppTheme.bgDark,
                  selectedColor: AppTheme.primaryYellow.withValues(alpha: 0.25),
                  side: BorderSide(
                    color: isAutoRotating ? AppTheme.primaryYellow : AppTheme.borderDark,
                  ),
                  label: const Text('Turntable', style: TextStyle(fontSize: 11)),
                  selected: isAutoRotating,
                  onSelected: onToggleAutoRotate,
                  avatar: Icon(
                    isAutoRotating ? Icons.rotate_right : Icons.screen_rotation,
                    size: 14,
                    color: isAutoRotating ? AppTheme.primaryYellow : AppTheme.textSecondary,
                  ),
                ),
                const SizedBox(width: 6),
                ActionChip(
                  backgroundColor: AppTheme.bgDark,
                  side: const BorderSide(color: AppTheme.borderDark),
                  label: const Text('Reset', style: TextStyle(fontSize: 11)),
                  onPressed: onResetCamera,
                  avatar: const Icon(
                    Icons.center_focus_strong,
                    size: 14,
                    color: AppTheme.toxicGreen,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
