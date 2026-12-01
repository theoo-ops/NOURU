import 'package:flutter_test/flutter_test.dart';

import '../lib/nouru_backend/logic/dates.dart';
import '../lib/nouru_backend/logic/search_text.dart';
import '../lib/nouru_backend/logic/summary_aggregator.dart';
import '../lib/nouru_backend/models/nutrients.dart';

Map<String, dynamic> log(String meal, Map<String, Object?>? n) => {'mealType': meal, 'nutrientsSnapshot': n};

Map<String, Object?> n(double kcal, [double p = 0, double c = 0, double f = 0, double fi = 0, double s = 0, double na = 0]) =>
    {'calories': kcal, 'protein': p, 'carbs': c, 'fat': f, 'fiber': fi, 'sugar': s, 'sodium': na};

void main() {
  group('aggregateDay', () {
    test('empty day', () {
      final d = aggregateDay([]);
      expect(d.totals, Nutrients.zero);
      expect(d.mealCount, 0);
    });

    test('sums every nutrient and counts distinct meals', () {
      final d = aggregateDay([
        log('breakfast', n(300, 10, 40, 8, 2, 5, 400)),
        log('lunch', n(520, 32, 53, 18, 1, 3, 980)),
        log('lunch', n(205, 4, 45, 0.4, 0.6, 0, 2)),
      ]);
      expect(d.totals, const Nutrients(calories: 1025, protein: 46, carbs: 138, fat: 26.4, fiber: 3.6, sugar: 8, sodium: 1382));
      expect(d.mealCount, 2);
    });

    test('rounds float noise and tolerates malformed snapshots', () {
      expect(aggregateDay([log('snack', n(0, 0.1)), log('snack', n(0, 0.2))]).totals.protein, 0.3);
      final d = aggregateDay([
        log('lunch', n(500, 20)),
        log('lunch', {'calories': 'abc', 'protein': -5}),
        log('lunch', null),
        log('brunch', n(1)),
      ]);
      expect(d.totals.calories, 501);
      expect(d.totals.protein, 20);
      expect(d.mealCount, 1);
    });
  });

  test('affectedDates', () {
    expect(affectedDates(null, '2026-12-01'), ['2026-12-01']);
    expect(affectedDates('2026-12-01', '2026-12-01'), ['2026-12-01']);
    expect(affectedDates('2026-11-30', '2026-12-01'), ['2026-11-30', '2026-12-01']);
    expect(affectedDates('2026-02-30', 'nope'), isEmpty);
  });

  group('dates', () {
    test('validation and arithmetic', () {
      expect(isValidDateKey('2026-02-28'), isTrue);
      expect(isValidDateKey('2026-02-30'), isFalse);
      expect(addDays('2026-12-31', 1), '2027-01-01');
      expect(daysBetween('2026-11-25', '2026-12-01'), 6);
      expect(dateKey(DateTime(2026, 3, 5, 23, 59)), '2026-03-05');
      expect(weekdayLabel('2026-12-01'), 'Tue');
    });

    test('ageOn handles birthdays', () {
      expect(ageOn('2002-05-14', '2026-05-13'), 23);
      expect(ageOn('2002-05-14', '2026-05-14'), 24);
    });

    test('checkLogDate bounds', () {
      final now = DateTime(2026, 12, 1, 10);
      expect(checkLogDate(null, now: now), '2026-12-01');
      expect(checkLogDate('2026-12-02', now: now), '2026-12-02');
      expect(() => checkLogDate('2026-12-03', now: now), throwsArgumentError);
      expect(() => checkLogDate('2025-01-01', now: now), throwsArgumentError);
    });
  });

  test('normalizeSearchText matches the seed keyword format', () {
    expect(normalizeSearchText('  Kare-Kare  '), 'kare kare');
    expect(normalizeSearchText('Piña Colada!'), 'pina colada');
    expect(normalizeSearchText('Halo-Halo'), 'halo halo');
  });
}
