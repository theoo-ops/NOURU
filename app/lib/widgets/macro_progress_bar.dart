import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

/// Thin rounded progress bar that animates when [progress] changes.
class ProgressTrack extends StatelessWidget {
  const ProgressTrack({
    super.key,
    required this.progress,
    required this.color,
    this.height = 5,
    this.trackColor = AppColors.track,
  });

  /// 0.0 – 1.0 (values outside are clamped).
  final double progress;
  final Color color;
  final double height;
  final Color trackColor;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: SizedBox(
        width: double.infinity,
        height: height,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: trackColor),
            TweenAnimationBuilder<double>(
              tween: Tween(end: progress.clamp(0.0, 1.0)),
              duration: AppDurations.chart,
              curve: Curves.easeOutCubic,
              builder: (context, value, child) => FractionallySizedBox(
                alignment: Alignment.centerLeft,
                widthFactor: value,
                heightFactor: 1,
                child: child,
              ),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Protein / 72 / 100 g" plus a coloured bar (Today screen).
class MacroProgressBar extends StatelessWidget {
  const MacroProgressBar({
    super.key,
    required this.label,
    required this.current,
    required this.goal,
    required this.color,
    this.unit = 'g',
  });

  final String label;
  final double current;
  final int goal;
  final Color color;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: AppTextStyles.caption),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            goal <= 0
                ? '${Formatters.number(current)} $unit'
                : '${Formatters.number(current)} / ${Formatters.number(goal)} $unit',
            style: AppTextStyles.caption.copyWith(
              color: AppColors.textPrimary,
              fontWeight: FontWeight.w600,
              fontSize: 11.5,
            ),
          ),
        ),
        const SizedBox(height: 6),
        ProgressTrack(progress: goal <= 0 ? 0.0 : current / goal, color: color),
      ],
    );
  }
}
