import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../data/mock_data.dart';
import '../models/insights_data.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/charts/bar_chart.dart';
import '../widgets/charts/donut_chart.dart';
import '../widgets/charts/line_chart.dart';
import '../widgets/section_header.dart';
import '../widgets/segmented_toggle.dart';

/// "Your nutrition story": calorie bars, weight trend and macro donut.
class InsightsScreen extends StatefulWidget {
  const InsightsScreen({super.key});

  @override
  State<InsightsScreen> createState() => _InsightsScreenState();
}

class _InsightsScreenState extends State<InsightsScreen> {
  InsightsPeriod _period = InsightsPeriod.week;

  /// Tapped bar; null highlights the latest one.
  int? _selectedBar;

  static Color _macroColor(String label) => switch (label) {
        'Carbs' => AppColors.carbs,
        'Protein' => AppColors.protein,
        _ => AppColors.fats,
      };

  @override
  Widget build(BuildContext context) {
    final series = MockData.calorieSeries(_period, DateTime.now());
    final weights = MockData.weightTrend;
    final weightChange = weights.last - weights.first;

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          const PageHeader(
            title: 'Your nutrition story',
            subtitle: 'Small steps. Meaningful progress.',
          ),
          const SizedBox(height: 16),
          SegmentedToggle<InsightsPeriod>(
            options: InsightsPeriod.values,
            selected: _period,
            labelBuilder: (p) => p.label,
            onChanged: (p) => setState(() {
              _period = p;
              _selectedBar = null;
            }),
          ),
          const SizedBox(height: 16),

          // Calorie intake
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('Calorie intake', style: AppTextStyles.cardTitle),
                    ),
                    Text(series.rangeLabel, style: AppTextStyles.caption),
                  ],
                ),
                const SizedBox(height: 6),
                _ValueWithUnit(
                  value: Formatters.number(series.average),
                  unit: 'kcal / day avg.',
                ),
                const SizedBox(height: 14),
                SizedBox(
                  height: 150,
                  child: CalorieBarChart(
                    values: series.values,
                    labels: series.labels,
                    highlightIndex: _selectedBar ?? series.values.length - 1,
                    onBarTap: (i) => setState(() => _selectedBar = i),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Weight progress
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Weight progress', style: AppTextStyles.cardTitle),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      '${Formatters.decimal(weights.last)} kg',
                      style: AppTextStyles.bigNumber.copyWith(fontSize: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          '${weightChange <= 0 ? '−' : '+'}${Formatters.decimal(weightChange.abs())} kg this month',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.success,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                SizedBox(height: 70, child: WeightLineChart(values: weights)),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Macronutrient allocation
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Macronutrient allocation', style: AppTextStyles.cardTitle),
                const SizedBox(height: 14),
                Row(
                  children: [
                    SizedBox(
                      width: 104,
                      child: DonutChart(
                        segments: [
                          for (final slice in MockData.macroSplit)
                            DonutSegment(
                              value: slice.percent.toDouble(),
                              color: _macroColor(slice.label),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 24),
                    Expanded(
                      child: Column(
                        children: [
                          for (final slice in MockData.macroSplit)
                            Padding(
                              padding: const EdgeInsets.symmetric(vertical: 6),
                              child: DonutLegendItem(
                                color: _macroColor(slice.label),
                                label: slice.label,
                                percent: slice.percent,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Big number followed by a small unit on the same baseline.
class _ValueWithUnit extends StatelessWidget {
  const _ValueWithUnit({required this.value, required this.unit});

  final String value;
  final String unit;

  @override
  Widget build(BuildContext context) {
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: value,
            style: AppTextStyles.bigNumber.copyWith(fontSize: 26),
          ),
          TextSpan(text: '  $unit', style: AppTextStyles.subtitle),
        ],
      ),
    );
  }
}
