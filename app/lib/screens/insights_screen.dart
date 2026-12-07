import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/insights_data.dart';
import '../providers/daily_log_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/charts/bar_chart.dart';
import '../widgets/charts/donut_chart.dart';
import '../widgets/section_header.dart';
import '../widgets/segmented_toggle.dart';

/// "Your nutrition story": calorie bars, weight status and macro donut.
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
    final log = context.watch<DailyLogProvider>();
    final now = DateTime.now();
    final series = log.calorieSeries(_period, now);
    final macroSplit = log.macroSplit(_period, now);
    final hasMacros = macroSplit.any((s) => s.percent > 0);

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
                      child:
                          Text('Calorie intake', style: AppTextStyles.cardTitle),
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
                if (series.average == 0) ...[
                  const SizedBox(height: 8),
                  Text(
                    'Log meals to see your calorie trend.',
                    style: AppTextStyles.caption,
                  ),
                ],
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
                      '—',
                      style: AppTextStyles.bigNumber.copyWith(fontSize: 26),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.only(bottom: 5),
                        child: Text(
                          'No weigh-ins logged yet',
                          style: AppTextStyles.caption,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  'Track your weight over time once weigh-ins are added.',
                  style: AppTextStyles.caption,
                ),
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
                          for (final slice in macroSplit)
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
                          for (final slice in macroSplit)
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
                if (!hasMacros) ...[
                  const SizedBox(height: 10),
                  Text(
                    'Log meals to see your macro breakdown.',
                    style: AppTextStyles.caption,
                  ),
                ],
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
