/// Food logging. Replaces the onFoodLogWrite trigger.
///
/// Every add / update / delete:
///   1. writes the log,
///   2. recomputes that day's dailySummaries doc from the day's logs (so the
///      summary always self-heals), and
///   3. on add: updates recentFoods and bumps the Pinoy dish popularity.
/// Offline: Firestore queues the writes locally and the UI (via the watch*
/// streams) updates immediately; the returned futures complete once synced,
/// so don't block the UI on them.
library;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../logic/dates.dart';
import '../logic/summary_aggregator.dart';
import '../models/food.dart';
import '../models/logs.dart';
import '../models/nutrients.dart';
import '../models/profile.dart';
import 'firestore_refs.dart';

class FoodLogService {
  FoodLogService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  /// Today's (or [date]'s) entries in logging order, optionally one meal only.
  Stream<List<FoodLog>> watchDay(String date, {MealType? meal}) {
    Query<Map<String, dynamic>> q = refs.foodLogs().where('date', isEqualTo: date);
    if (meal != null) q = q.where('mealType', isEqualTo: meal.name);
    return q.orderBy('loggedAt').snapshots().map((s) => s.docs.map((d) => FoodLog.fromMap(d.id, d.data())).toList());
  }

  /// Meal diary history, newest first.
  Future<List<FoodLog>> history({MealType? meal, int limit = 50, DocumentSnapshot? startAfter}) async {
    Query<Map<String, dynamic>> q = refs.foodLogs();
    if (meal != null) q = q.where('mealType', isEqualTo: meal.name);
    q = q.orderBy('date', descending: true).orderBy('loggedAt', descending: true).limit(limit);
    if (startAfter != null) q = q.startAfterDocument(startAfter);
    final snap = await q.get();
    return snap.docs.map((d) => FoodLog.fromMap(d.id, d.data())).toList();
  }

  Stream<DailySummary> watchSummary(String date) =>
      refs.summary(date).snapshots().map((s) => DailySummary.fromMap(date, s.data()));

  /// Adds a log and returns its id.
  Future<String> addLog(FoodLog log) async {
    checkLogDate(log.date);
    final ref = refs.foodLogs().doc();
    await ref.set({...log.toMap(), 'loggedAt': FieldValue.serverTimestamp()});

    await Future.wait([
      recomputeDay(log.date),
      _safely('recentFoods', () => _touchRecent(log)),
      if (log.source == FoodSource.pinoy && log.foodRefId != null)
        _safely('popularity', () => refs.foods().doc(log.foodRefId).update({'popularity': FieldValue.increment(1)})),
    ]);
    return ref.id;
  }

  /// Replaces an existing log (e.g. changed quantity, meal or date).
  Future<void> updateLog(String logId, FoodLog updated) async {
    checkLogDate(updated.date);
    final ref = refs.foodLogs().doc(logId);
    final before = await ref.get();
    final oldDate = before.data()?['date'] as String?;
    final loggedAt = before.data()?['loggedAt'] ?? FieldValue.serverTimestamp();
    await ref.set({...updated.toMap(), 'loggedAt': loggedAt});
    for (final d in affectedDates(oldDate, updated.date)) {
      await recomputeDay(d);
    }
  }

  /// Deletes a log (and its meal photo, if any).
  Future<void> deleteLog(String logId) async {
    final ref = refs.foodLogs().doc(logId);
    final snap = await ref.get();
    if (!snap.exists) return;
    final date = snap.data()!['date'] as String?;
    final photoId = snap.data()!['photoId'] as String?;
    await ref.delete();
    if (photoId != null) await _safely('photo', () => refs.images().doc(photoId).delete());
    if (date != null && isValidDateKey(date)) await recomputeDay(date);
  }

  /// Rebuilds dailySummaries/{date} from that day's logs, keeping waterGlasses.
  Future<void> recomputeDay(String date) async {
    final logs = await refs.foodLogs().where('date', isEqualTo: date).get();
    final day = aggregateDay(logs.docs.map((d) => d.data()));
    final summaryRef = refs.summary(date);
    final existing = await summaryRef.get();
    final water = (existing.data()?['waterGlasses'] as num?)?.round() ?? 0;
    await summaryRef.set({
      'date': date,
      'totals': day.totals.toMap(),
      'mealCount': day.mealCount,
      'waterGlasses': water,
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> _touchRecent(FoodLog log) async {
    final id = log.foodRefId;
    if (id == null || log.source == FoodSource.custom) return;
    final perUnit = log.nutrientsSnapshot.scale(1 / (log.quantity > 0 ? log.quantity : 1)).rounded();
    await refs.recentFoods().doc(id).set({
      'source': log.source.name,
      'refId': id,
      'name': log.name,
      'servingUnit': log.servingUnit,
      'lastQuantity': log.quantity,
      'nutrientsPerUnit': perUnit.toMap(),
      'useCount': FieldValue.increment(1),
      'lastUsedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  /// Recent tab: most recently logged foods.
  Future<List<({String refId, FoodSource source, String name, String servingUnit, Nutrients perUnit})>> recentFoods(
      {int limit = 20}) async {
    final snap = await refs.recentFoods().orderBy('lastUsedAt', descending: true).limit(limit).get();
    return snap.docs
        .map((d) => (
              refId: d.id,
              source: foodSourceFrom(d.data()['source']),
              name: (d.data()['name'] as String?) ?? '',
              servingUnit: (d.data()['servingUnit'] as String?) ?? '',
              perUnit: Nutrients.fromMap(d.data()['nutrientsPerUnit']),
            ))
        .toList();
  }

  /// Side effects shouldn't fail the log itself.
  Future<void> _safely(String what, Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      debugPrint('FoodLogService: $what update skipped: $e');
    }
  }
}
