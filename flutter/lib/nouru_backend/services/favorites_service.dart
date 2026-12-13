/// Persisted favorite foods under `users/{uid}/favorites/{foodRefId}`.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../models/food.dart';
import '../models/nutrients.dart';
import 'firestore_refs.dart';

class FavoriteFood {
  const FavoriteFood({
    required this.refId,
    required this.source,
    required this.name,
    required this.nutrients,
    this.servingLabel,
    this.addedAt,
  });

  final String refId;
  final FoodSource source;
  final String name;
  final String? servingLabel;
  final Nutrients nutrients;
  final DateTime? addedAt;

  factory FavoriteFood.fromMap(String id, Map<String, dynamic> m) {
    final ts = m['addedAt'];
    return FavoriteFood(
      refId: id,
      source: foodSourceFrom(m['source']),
      name: (m['name'] as String?) ?? '',
      servingLabel: m['servingLabel'] as String?,
      nutrients: Nutrients.fromMap(m['nutrients']),
      addedAt: ts == null ? null : (ts as dynamic).toDate() as DateTime,
    );
  }
}

class FavoritesService {
  FavoritesService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  Stream<List<FavoriteFood>> watchFavorites() => refs
      .favorites()
      .orderBy('addedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => FavoriteFood.fromMap(d.id, d.data())).toList());

  Future<void> addFavorite({
    required String refId,
    required FoodSource source,
    required String name,
    String? servingLabel,
    required Nutrients nutrients,
  }) async {
    final trimmedName = name.trim();
    final safeName = trimmedName.length > 120 ? trimmedName.substring(0, 120) : trimmedName;
    final trimmedServing = servingLabel?.trim();
    final safeServing = trimmedServing == null || trimmedServing.isEmpty
        ? null
        : (trimmedServing.length > 60 ? trimmedServing.substring(0, 60) : trimmedServing);
    await refs.favorites().doc(refId).set({
      'source': source.name,
      'name': safeName.isEmpty ? refId : safeName,
      'servingLabel': safeServing,
      'nutrients': nutrients.rounded().toMap(),
      'addedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> removeFavorite(String refId) => refs.favorites().doc(refId).delete();
}
