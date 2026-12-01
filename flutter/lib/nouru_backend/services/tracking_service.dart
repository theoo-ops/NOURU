/// Water and weight. Replaces the logWater / logWeight functions and the
/// onWeightEntryWrite trigger.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../config.dart';
import '../logic/dates.dart';
import '../models/nutrients.dart';
import 'firestore_refs.dart';

class TrackingService {
  TrackingService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  /// Adds (or with a negative [delta], removes) glasses of water. Returns the new total.
  Future<int> logWater(int delta, {String? date}) async {
    if (delta == 0 || delta.abs() > 20) throw ArgumentError.value(delta, 'delta', 'Use -20..20, not 0');
    final day = checkLogDate(date);
    final ref = refs.summary(day);

    return refs.db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      final data = snap.data();
      final current = (data?['waterGlasses'] as num?)?.round() ?? 0;
      final next = (current + delta).clamp(0, maxWaterGlasses).toInt();
      tx.set(ref, {
        'date': day,
        'waterGlasses': next,
        'totals': data?['totals'] ?? Nutrients.zero.toMap(),
        'mealCount': (data?['mealCount'] as num?)?.round() ?? 0,
        'updatedAt': FieldValue.serverTimestamp(),
      });
      return next;
    });
  }

  /// Records the day's weight (one entry per day; logging again overwrites).
  /// Returns the profile's current weight afterwards.
  Future<double?> logWeight(double weightKg, {String? date}) async {
    if (weightKg < 20 || weightKg > 400) throw ArgumentError.value(weightKg, 'weightKg', 'Use 20..400 kg');
    final day = checkLogDate(date);
    await refs.weightEntries().doc(day).set({
      'date': day,
      'weightKg': roundTo(weightKg, 1),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return syncCurrentWeight();
  }

  Future<double?> deleteWeight(String date) async {
    await refs.weightEntries().doc(date).delete();
    return syncCurrentWeight();
  }

  /// Copies the newest weight entry onto users/{uid}.currentWeightKg.
  Future<double?> syncCurrentWeight() async {
    final latest = await refs.weightEntries().orderBy('date', descending: true).limit(1).get();
    final value = latest.docs.isEmpty ? null : roundTo((latest.docs.first.data()['weightKg'] as num).toDouble(), 1);
    await refs.user().update({'currentWeightKg': value});
    return value;
  }

  /// Weight entries between two dates (inclusive), oldest first.
  Future<List<({String date, double weightKg})>> weights(String start, String end) async {
    final snap = await refs
        .weightEntries()
        .where('date', isGreaterThanOrEqualTo: start)
        .where('date', isLessThanOrEqualTo: end)
        .orderBy('date')
        .get();
    return snap.docs.map((d) => (date: d.id, weightKg: (d.data()['weightKg'] as num).toDouble())).toList();
  }
}
