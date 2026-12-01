/// Insights screen data. Replaces the getInsights function.
/// Reads only dailySummaries (one doc per day: max 366 reads for a year view)
/// and weightEntries, never raw food logs.
library;

import '../logic/dates.dart';
import '../logic/insights_builder.dart';
import '../models/logs.dart';
import '../models/profile.dart';
import 'firestore_refs.dart';

class InsightsService {
  InsightsService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  Future<Insights> getInsights(InsightPeriod period, {String? endDate}) async {
    final end = endDate ?? dateKey();
    final range = periodRange(period, end);

    final results = await Future.wait([
      refs.summaries().where('date', isGreaterThanOrEqualTo: range.start).where('date', isLessThanOrEqualTo: end).get(),
      refs
          .weightEntries()
          .where('date', isGreaterThanOrEqualTo: range.start)
          .where('date', isLessThanOrEqualTo: end)
          .orderBy('date')
          .get(),
    ]);
    final goalsSnap = await refs.goals().get();

    return buildInsights(
      period: period,
      endDate: end,
      summaries: results[0].docs.map((d) => DailySummary.fromMap(d.id, d.data())).toList(),
      weights: results[1].docs.map((d) => WeightPoint(d.id, (d.data()['weightKg'] as num).toDouble())).toList(),
      calorieTarget: goalsSnap.exists ? Goals.fromMap(goalsSnap.data()).calorieTarget : null,
    );
  }
}
