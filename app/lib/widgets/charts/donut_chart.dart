import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

class DonutSegment {
  const DonutSegment({required this.value, required this.color});

  final double value;
  final Color color;
}

/// Ring split into coloured segments with small gaps. Square, fills the
/// available width.
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, this.thickness = 16});

  final List<DonutSegment> segments;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(painter: _DonutPainter(segments, thickness)),
    );
  }
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.segments, this.thickness);

  final List<DonutSegment> segments;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(thickness / 2);
    final total = segments.fold<double>(0, (sum, s) => sum + s.value);
    if (total <= 0) {
      canvas.drawOval(
        rect,
        Paint()
          ..color = AppColors.ringTrack
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness,
      );
      return;
    }

    final gap = segments.length > 1 ? 0.05 : 0.0;
    var start = -math.pi / 2;

    for (final segment in segments) {
      final sweep = 2 * math.pi * segment.value / total;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.0, sweep - gap),
        false,
        Paint()
          ..color = segment.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = thickness,
      );
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter oldDelegate) =>
      oldDelegate.segments != segments || oldDelegate.thickness != thickness;
}

/// Legend row: coloured dot, label and percentage.
class DonutLegendItem extends StatelessWidget {
  const DonutLegendItem({
    super.key,
    required this.color,
    required this.label,
    required this.percent,
  });

  final Color color;
  final String label;
  final int percent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label,
            style: AppTextStyles.caption.copyWith(
              fontSize: 12,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Text(
          '$percent%',
          style: AppTextStyles.caption.copyWith(
            fontSize: 12,
            color: AppColors.textPrimary,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }
}
