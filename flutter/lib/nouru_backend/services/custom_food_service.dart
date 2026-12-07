/// CRUD for user-created foods under `users/{uid}/customFoods/{id}`.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../logic/search_text.dart';
import '../models/custom_food.dart';
import 'firestore_refs.dart';

class CustomFoodService {
  CustomFoodService([FirestoreRefs? refs]) : refs = refs ?? FirestoreRefs();
  final FirestoreRefs refs;

  /// Live list of the signed-in user's custom foods, most recently updated first.
  Stream<List<CustomFood>> watchCustomFoods() => refs
      .customFoods()
      .orderBy('updatedAt', descending: true)
      .snapshots()
      .map((s) => s.docs.map((d) => CustomFood.fromMap(d.id, d.data())).toList());

  Future<CustomFood?> getCustomFood(String id) async {
    final snap = await refs.customFoods().doc(id).get();
    final data = snap.data();
    if (!snap.exists || data == null) return null;
    return CustomFood.fromMap(snap.id, data);
  }

  Future<String> createCustomFood(CustomFood food) async {
    _validate(food);
    final ref = refs.customFoods().doc();
    final keywords = buildSearchKeywords([food.name, food.brand, food.category]);
    await ref.set({
      ...food.toMap(keywords: keywords),
      'createdAt': FieldValue.serverTimestamp(),
      'updatedAt': FieldValue.serverTimestamp(),
    });
    return ref.id;
  }

  /// Updates an existing custom food while keeping its original `createdAt`.
  Future<void> updateCustomFood(String id, CustomFood food) async {
    _validate(food);
    final keywords = buildSearchKeywords([food.name, food.brand, food.category]);
    await refs.customFoods().doc(id).update({
      ...food.toMap(keywords: keywords),
      'updatedAt': FieldValue.serverTimestamp(),
    });
  }

  Future<void> deleteCustomFood(String id) => refs.customFoods().doc(id).delete();

  void _validate(CustomFood food) {
    final name = food.name.trim();
    if (name.isEmpty || name.length > 120) {
      throw ArgumentError.value(food.name, 'name', 'Name must be 1–120 characters');
    }
    final serving = food.servingLabel.trim();
    if (serving.isEmpty || serving.length > 60) {
      throw ArgumentError.value(food.servingLabel, 'servingLabel', 'Serving label must be 1–60 characters');
    }
    final brand = food.brand?.trim();
    if (brand != null && brand.length > 60) {
      throw ArgumentError.value(food.brand, 'brand', 'Brand must be at most 60 characters');
    }
    final category = food.category?.trim();
    if (category != null && category.length > 40) {
      throw ArgumentError.value(food.category, 'category', 'Category must be at most 40 characters');
    }
    final g = food.servingGrams;
    if (g != null && (g < 1 || g > 5000)) {
      throw ArgumentError.value(g, 'servingGrams', 'Serving grams must be between 1 and 5000');
    }
  }
}
