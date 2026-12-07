enum InsightsPeriod {
  week('Week'),
  month('Month'),
  year('Year');

  const InsightsPeriod(this.label);

  final String label;
}

/// Calorie intake values for the Insights bar chart.
class CalorieSeries {
  const CalorieSeries({
    required this.labels,
    required this.values,
    required this.rangeLabel,
  });

  final List<String> labels;
  final List<int> values;

  /// e.g. "Jun 9–15"
  final String rangeLabel;

  int get average =>
      values.isEmpty ? 0 : (values.reduce((a, b) => a + b) / values.length).round();
}

/// One slice of the macronutrient donut.
class MacroSlice {
  const MacroSlice({required this.label, required this.percent});

  final String label;
  final int percent;
}
