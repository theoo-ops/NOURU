import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Calorie intake bars with "2k / 1k / 0" axis labels. One bar is
/// highlighted; tapping a bar calls [onBarTap] with its index.
class CalorieBarChart extends StatelessWidget {
  const CalorieBarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.highlightIndex,
    this.onBarTap,
  });

  final List<int> values;
  final List<String> labels;
  final int highlightIndex;
  final ValueChanged<int>? onBarTap;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = Size(constraints.maxWidth, constraints.maxHeight);
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: onBarTap == null
              ? null
              : (details) {
                  final index = _BarChartPainter.indexAt(
                    details.localPosition.dx,
                    size.width,
                    values.length,
                  );
                  if (index != null) onBarTap!(index);
                },
          child: CustomPaint(
            size: size,
            painter: _BarChartPainter(
              values: values,
              labels: labels,
              highlightIndex: highlightIndex,
              labelStyle: AppTextStyles.caption.copyWith(
                fontSize: 10,
                color: AppColors.textMuted,
              ),
            ),
          ),
        );
      },
    );
  }
}

class _BarChartPainter extends CustomPainter {
  _BarChartPainter({
    required this.values,
    required this.labels,
    required this.highlightIndex,
    required this.labelStyle,
  });

  final List<int> values;
  final List<String> labels;
  final int highlightIndex;
  final TextStyle labelStyle;

  static const double axisWidth = 26;
  static const double labelHeight = 20;
  static const double topPadding = 6;

  /// Which bar slot [dx] falls in, or null if it is on the axis.
  static int? indexAt(double dx, double width, int count) {
    if (count == 0 || dx < axisWidth) return null;
    final slot = (width - axisWidth) / count;
    return ((dx - axisWidth) / slot).floor().clamp(0, count - 1);
  }

  /// Rounds the max up to the next 1,000 so labels read "1k", "2k"...
  double get _maxY {
    final maxValue = values.isEmpty ? 0 : values.reduce(math.max);
    return math.max(1000, (maxValue / 1000).ceil() * 1000).toDouble();
  }

  static String _axisLabel(double v) =>
      v == 0 ? '0' : '${(v / 1000).toStringAsFixed(v % 1000 == 0 ? 0 : 1)}k';

  void _paintText(Canvas canvas, String text, Offset center) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: labelStyle),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
      canvas,
      center - Offset(painter.width / 2, painter.height / 2),
    );
    painter.dispose();
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final maxY = _maxY;
    final chartBottom = size.height - labelHeight;
    final chartHeight = chartBottom - topPadding;

    // Y axis labels: max, half, 0.
    for (final v in [maxY, maxY / 2, 0.0]) {
      final y = chartBottom - v / maxY * chartHeight;
      _paintText(canvas, _axisLabel(v), Offset(axisWidth / 2 - 4, y));
    }

    final slot = (size.width - axisWidth) / values.length;
    final barWidth = math.min(slot * 0.56, 28.0);
    final barPaint = Paint();

    for (var i = 0; i < values.length; i++) {
      final h = values[i] / maxY * chartHeight;
      final left = axisWidth + slot * i + (slot - barWidth) / 2;
      barPaint.color = i == highlightIndex ? AppColors.primary : AppColors.chartBar;
      canvas.drawRRect(
        RRect.fromRectAndCorners(
          Rect.fromLTWH(left, chartBottom - h, barWidth, h),
          topLeft: const Radius.circular(4),
          topRight: const Radius.circular(4),
        ),
        barPaint,
      );
      if (i < labels.length) {
        _paintText(
          canvas,
          labels[i],
          Offset(left + barWidth / 2, chartBottom + labelHeight / 2 + 2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_BarChartPainter oldDelegate) =>
      oldDelegate.highlightIndex != highlightIndex ||
      !listEquals(oldDelegate.values, values) ||
      !listEquals(oldDelegate.labels, labels);
}
