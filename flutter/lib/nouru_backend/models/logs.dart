/// Food log entries and daily summaries.
library;

import 'food.dart';
import 'nutrients.dart';
import 'profile.dart';

/// users/{uid}/foodLogs/{logId}
class FoodLog {
  const FoodLog({
    this.id,
    required this.date,
    required this.mealType,
    required this.source,
    required this.name,
    required this.quantity,
    required this.servingUnit,
    required this.nutrientsSnapshot,
    this.foodRefId,
    this.photoId,
    this.loggedAt,
  });

  final String? id;

  /// YYYY-MM-DD in the user's local calendar.
  final String date;
  final MealType mealType;
  final FoodSource source;
  final String? foodRefId;
  final String name;
  final double quantity;
  final String servingUnit;

  /// Nutrients for the whole entry (per-serving nutrients x quantity).
  final Nutrients nutrientsSnapshot;
  final String? photoId;
  final DateTime? loggedAt;

  /// Builds a log from a food the user picked on the Food details screen.
  factory FoodLog.fromFood({
    required NormalizedFood food,
    required ServingSize serving,
    required double quantity,
    required MealType mealType,
    required String date,
    String? photoId,
  }) =>
      FoodLog(
        date: date,
        mealType: mealType,
        source: food.source,
        foodRefId: food.refId,
        name: food.name,
        quantity: quantity,
        servingUnit: serving.label,
        nutrientsSnapshot: food.nutrientsFor(serving, quantity),
        photoId: photoId,
      );

  /// Firestore fields without loggedAt (services add the server timestamp).
  Map<String, Object?> toMap() => {
        'date': date,
        'mealType': mealType.name,
        'source': source.name,
        'foodRefId': foodRefId,
        'name': name,
        'quantity': quantity,
        'servingUnit': servingUnit,
        'nutrientsSnapshot': nutrientsSnapshot.rounded().toMap(),
        'photoId': photoId,
      };

  factory FoodLog.fromMap(String id, Map<String, dynamic> m) {
    final ts = m['loggedAt'];
    return FoodLog(
      id: id,
      date: (m['date'] as String?) ?? '',
      mealType: mealTypeFrom(m['mealType']),
      source: foodSourceFrom(m['source']),
      foodRefId: m['foodRefId'] as String?,
      name: (m['name'] as String?) ?? '',
      quantity: (m['quantity'] as num?)?.toDouble() ?? 1,
      servingUnit: (m['servingUnit'] as String?) ?? '',
      nutrientsSnapshot: Nutrients.fromMap(m['nutrientsSnapshot']),
      photoId: m['photoId'] as String?,
      // Firestore Timestamp has toDate(); avoid importing cloud_firestore into models.
      loggedAt: ts == null ? null : (ts as dynamic).toDate() as DateTime,
    );
  }
}

/// users/{uid}/dailySummaries/{YYYY-MM-DD}
class DailySummary {
  const DailySummary({
    required this.date,
    this.totals = Nutrients.zero,
    this.waterGlasses = 0,
    this.mealCount = 0,
  });

  final String date;
  final Nutrients totals;
  final int waterGlasses;

  /// Distinct meal types (breakfast/lunch/dinner/snack) logged that day, 0..4.
  final int mealCount;

  factory DailySummary.fromMap(String date, Map<String, dynamic>? m) => m == null
      ? DailySummary(date: date)
      : DailySummary(
          date: date,
          totals: Nutrients.fromMap(m['totals']),
          waterGlasses: (m['waterGlasses'] as num?)?.round() ?? 0,
          mealCount: (m['mealCount'] as num?)?.round() ?? 0,
        );
}
