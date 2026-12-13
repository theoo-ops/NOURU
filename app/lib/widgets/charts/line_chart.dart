import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';

/// Minimal weight trend line with a dot on the latest value. Fills its
/// parent, so give it a height (e.g. a SizedBox).
class WeightLineChart extends StatelessWidget {
  const WeightLineChart({super.key, required this.values});

  final List<double> values;

  @override
  Widget build(BuildContext context) {
    return SizedBox.expand(
      child: CustomPaint(painter: _LinePainter(values)),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(this.values);

  final List<double> values;

  static const double _pad = 6;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.length < 2) return;
    final minV = values.reduce(math.min) - 0.2;
    final maxV = values.reduce(math.max) + 0.2;
    final range = maxV - minV;

    Offset point(int i) => Offset(
          _pad + i * (size.width - 2 * _pad) / (values.length - 1),
          _pad + (1 - (values[i] - minV) / range) * (size.height - 2 * _pad),
        );

    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < values.length; i++) {
      path.lineTo(point(i).dx, point(i).dy);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.accent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );

    final last = point(values.length - 1);
    canvas.drawCircle(last, 4.5, Paint()..color = AppColors.primary);
  }

  @override
  bool shouldRepaint(_LinePainter oldDelegate) =>
      !listEquals(oldDelegate.values, values);
}
