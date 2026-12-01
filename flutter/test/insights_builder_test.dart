import 'package:flutter_test/flutter_test.dart';

import '../lib/nouru_backend/logic/insights_builder.dart';
import '../lib/nouru_backend/models/logs.dart';
import '../lib/nouru_backend/models/nutrients.dart';

DailySummary day(String date, double kcal, [double p = 0, double c = 0, double f = 0, int water = 0]) =>
    DailySummary(date: date, totals: Nutrients(calories: kcal, protein: p, carbs: c, fat: f), waterGlasses: water);

void main() {
  test('periodRange', () {
    expect(periodRange(InsightPeriod.week, '2026-12-01'), (start: '2026-11-25', end: '2026-12-01'));
    expect(periodRange(InsightPeriod.month, '2026-12-01'), (start: '2026-11-02', end: '2026-12-01'));
    expect(periodRange(InsightPeriod.year, '2026-12-01'), (start: '2026-01-01', end: '2026-12-01'));
    expect(periodRange(InsightPeriod.year, '2026-03-15'), (start: '2025-04-01', end: '2026-03-15'));
  });

  test('percentages always sum to 100', () {
    expect(percentages([1, 1, 1]), [34, 33, 33]);
    expect(percentages([0, 0, 0]), [0, 0, 0]);
    expect(percentages([123, 456, 789]).reduce((a, b) => a + b), 100);
  });

  test('weekly view', () {
    final r = buildInsights(
      period: InsightPeriod.week,
      endDate: '2026-12-01',
      summaries: [
        day('2026-11-29', 1800, 90, 200, 60, 6),
        day('2026-12-01', 1600, 80, 180, 50, 8),
        day('2026-11-27', 0, 0, 0, 0, 4),
        day('2026-11-01', 3000),
      ],
      weights: const [WeightPoint('2026-11-25', 59.2), WeightPoint('2026-12-01', 58.5)],
      calorieTarget: 1800,
    );
    expect(r.caloriePoints.length, 7);
    expect(r.caloriePoints.first.label, 'Wed');
    expect(r.caloriePoints.last.label, 'Tue');
    expect(r.daysLogged, 2);
    expect(r.averageDailyCalories, 1700);
    expect(r.daysOnTarget, 1);
    expect(r.startKg, 59.2);
    expect(r.latestKg, 58.5);
    expect(r.changeKg, -0.7);
    expect(r.proteinG, 85);
    expect(r.proteinPct + r.carbsPct + r.fatPct, 100);
    expect(r.averageWaterGlasses, 6);
  });

  test('yearly view', () {
    final r = buildInsights(
      period: InsightPeriod.year,
      endDate: '2026-12-01',
      summaries: [day('2026-11-10', 2000), day('2026-11-11', 1000), day('2026-01-05', 1500)],
      weights: const [WeightPoint('2026-11-01', 60), WeightPoint('2026-11-20', 59)],
      calorieTarget: null,
    );
    expect(r.caloriePoints.length, 12);
    expect(r.caloriePoints[0].label, 'Jan');
    expect(r.caloriePoints[0].calories, 1500);
    expect(r.caloriePoints[10].calories, 1500);
    expect(r.caloriePoints[10].daysLogged, 2);
    expect(r.weightPoints.single.weightKg, 59.5);
  });

  test('no data', () {
    final r = buildInsights(period: InsightPeriod.month, endDate: '2026-12-01', summaries: [], weights: [], calorieTarget: 2000);
    expect(r.caloriePoints.length, 30);
    expect(r.averageDailyCalories, 0);
    expect(r.changeKg, isNull);
  });
}
