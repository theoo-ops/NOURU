/// Food search and details. Replaces the searchFoods / getFoodDetails functions.
///
/// One paginated list: Pinoy catalog matches first (by popularity), then
/// USDA results. Pass the returned [SearchPage.next] cursor to get the next page.
library;

import 'package:cloud_firestore/cloud_firestore.dart';

import '../config.dart';
import '../logic/search_text.dart';
import '../logic/usda_normalizer.dart';
import '../models/custom_food.dart';
import '../models/food.dart';
import '../models/nutrients.dart';
import 'firestore_refs.dart';
import 'usda_client.dart';

/// Categories used in `tools/data/pinoyFoods.ts` and `foods/{id}.category`.
const List<String> pinoyFoodCategories = [
  'Ulam',
  'Rice meal',
  'Soup',
  'Noodles',
  'Silog',
  'Breakfast',
  'Merienda',
  'Vegetables',
  'Rice',
  'Snack',
  'Dessert',
];

enum SearchScope { all, pinoy, usda }

/// Where the next page starts. Opaque to the UI: just pass it back.
class SearchCursor {
  const SearchCursor._pinoy(this.popularity, this.docId) : usdaIndex = null;
  const SearchCursor._usda(int this.usdaIndex)
      : popularity = null,
        docId = null;

  final num? popularity;
  final String? docId;
  final int? usdaIndex;

  bool get isUsda => usdaIndex != null;
}

class SearchPage {
  const SearchPage(this.items, this.next, this.warnings);
  final List<FoodSearchItem> items;

  /// Null when there are no more results.
  final SearchCursor? next;

  /// e.g. 'usda_unavailable' when USDA failed but Pinoy results were returned.
  final List<String> warnings;
}

class FoodDetails {
  const FoodDetails(this.food, this.warnings);
  final NormalizedFood food;

  /// e.g. 'stale_usda_cache' when USDA was down and an old copy was used.
  final List<String> warnings;
}

class FoodNotFoundException implements Exception {
  @override
  String toString() => 'Food not found.';
}

class FoodSearchService {
  FoodSearchService({FirestoreRefs? refs, UsdaClient? usda})
      : refs = refs ?? FirestoreRefs(),
        usda = usda ?? UsdaClient();

  final FirestoreRefs refs;
  final UsdaClient usda;

  /// [query] may be empty only with [SearchScope.pinoy] (= the Popular tab).
  /// Optional [category] filters Pinoy catalog results (exact match on `foods.category`).
  Future<SearchPage> search(
    String query, {
    SearchScope scope = SearchScope.all,
    String? category,
    int pageSize = 20,
    SearchCursor? cursor,
    bool includeBranded = false,
  }) async {
    final q = normalizeSearchText(query);
    if (scope != SearchScope.pinoy && q.length < 2) {
      throw ArgumentError.value(query, 'query', 'Type at least 2 characters');
    }
    final size = pageSize < 1 ? 1 : (pageSize > 50 ? 50 : pageSize);

    final items = <FoodSearchItem>[];
    final warnings = <String>[];
    SearchCursor? next;

    var usdaPhase = cursor?.isUsda ?? scope == SearchScope.usda;
    var usdaStart = cursor?.usdaIndex ?? 0;

    // Phase 1: Pinoy catalog.
    if (!usdaPhase) {
      final res = await _searchPinoy(q, category, size, cursor);
      items.addAll(res.items);
      if (res.next != null) {
        next = res.next;
      } else if (scope == SearchScope.all && q.length >= 2) {
        usdaPhase = true; // catalog exhausted: continue into USDA on this page
        usdaStart = 0;
      }
    }

    // Phase 2: USDA FoodData Central.
    if (usdaPhase && next == null) {
      final remaining = size - items.length;
      if (remaining <= 0) {
        next = SearchCursor._usda(usdaStart);
      } else {
        try {
          final res = await _readUsda(q, usdaStart, remaining, includeBranded);
          items.addAll(res.items);
          if (res.nextIndex != null) next = SearchCursor._usda(res.nextIndex!);
        } on UsdaException {
          if (items.isEmpty) rethrow;
          warnings.add('usda_unavailable');
        }
      }
    }
    return SearchPage(items, next, warnings);
  }

  Future<({List<FoodSearchItem> items, SearchCursor? next})> _searchPinoy(
    String q,
    String? category,
    int limit,
    SearchCursor? cursor,
  ) async {
    Query<Map<String, dynamic>> query = refs.foods();
    final filterCategoryClientSide = q.isNotEmpty && category != null;
    if (q.isNotEmpty) {
      query = query.where('searchKeywords', arrayContains: q);
    } else if (category != null) {
      query = query.where('category', isEqualTo: category);
    }
    query = query.orderBy('popularity', descending: true).orderBy(FieldPath.documentId, descending: true);
    if (cursor != null && !cursor.isUsda) query = query.startAfter([cursor.popularity, cursor.docId]);

    // When filtering a keyword query by category client-side, fetch up to 50
    // (the entire Pinoy catalog is ~57 dishes) so matches aren't missed.
    final fetchLimit = filterCategoryClientSide ? 50 : limit + 1;
    final snap = await query.limit(fetchLimit).get();
    final matchedDocs = filterCategoryClientSide
        ? snap.docs.where((d) => d.data()['category'] == category).toList()
        : snap.docs;
    final docs = matchedDocs.take(limit).toList();
    final items = docs.map((d) => pinoyToFood(d.id, d.data()).toSearchItem()).toList();
    final more = !filterCategoryClientSide && snap.docs.length > limit && docs.isNotEmpty;
    return (
      items: items,
      next: more ? SearchCursor._pinoy((docs.last.data()['popularity'] as num?) ?? 0, docs.last.id) : null,
    );
  }

  Future<({List<FoodSearchItem> items, int? nextIndex})> _readUsda(
    String q,
    int start,
    int count,
    bool includeBranded,
  ) async {
    final dataTypes = [...usdaDataTypes, if (includeBranded) 'Branded'];
    final items = <FoodSearchItem>[];
    var index = start;
    var total = 1 << 30;

    while (items.length < count && index < total && index < usdaMaxResults) {
      final page = await usda.search(query: q, pageNumber: index ~/ usdaPageSize + 1, dataTypes: dataTypes);
      total = page.totalHits;
      final offset = index % usdaPageSize;
      final slice = page.foods.skip(offset).take(count - items.length).toList();
      if (slice.isEmpty) break;
      for (final raw in slice) {
        try {
          items.add(normalizeUsdaSearchItem(raw));
        } on FormatException {
          // skip malformed record
        }
        index++;
      }
    }
    final limit = total < usdaMaxResults ? total : usdaMaxResults;
    return (items: items, nextIndex: index < limit ? index : null);
  }

  /// Full details for one food.
  Future<FoodDetails> getFoodDetails(FoodSource source, String refId) async {
    switch (source) {
      case FoodSource.pinoy:
        final snap = await refs.foods().doc(refId).get();
        if (!snap.exists) throw FoodNotFoundException();
        return FoodDetails(pinoyToFood(snap.id, snap.data()!), const []);
      case FoodSource.recipe:
        final snap = await refs.recipes().doc(refId).get();
        if (!snap.exists) throw FoodNotFoundException();
        return FoodDetails(recipeToFood(snap.id, snap.data()!), const []);
      case FoodSource.usda:
        try {
          final r = await usda.getFood(refId);
          return FoodDetails(r.food, r.isStale ? const ['stale_usda_cache'] : const []);
        } on UsdaException catch (e) {
          if (e.kind == UsdaErrorKind.notFound) throw FoodNotFoundException();
          rethrow;
        }
      case FoodSource.custom:
        final snap = await refs.customFoods().doc(refId).get();
        if (!snap.exists || snap.data() == null) throw FoodNotFoundException();
        return FoodDetails(CustomFood.fromMap(snap.id, snap.data()!).toNormalizedFood(), const []);
    }
  }
}

/// foods/{id} document -> NormalizedFood.
NormalizedFood pinoyToFood(String id, Map<String, dynamic> d) {
  final sizes = (d['servingSizes'] as List? ?? []).map(ServingSize.fromMap).toList();
  final safeSizes = sizes.isEmpty ? const [ServingSize(label: '1 serving')] : sizes;
  final idxRaw = d['defaultServingIndex'];
  final idx = idxRaw is int && idxRaw >= 0 && idxRaw < safeSizes.length ? idxRaw : 0;
  final perServing = Nutrients.fromMap(d['nutrientsPerServing']);
  final grams = safeSizes[idx].grams;
  return NormalizedFood(
    source: FoodSource.pinoy,
    refId: id,
    name: (d['name'] as String?) ?? id,
    subtitle: (d['localName'] as String?) ?? (d['category'] as String?),
    category: d['category'] as String?,
    servingSizes: safeSizes,
    defaultServingIndex: idx,
    nutrientsPerServing: perServing.rounded(),
    nutrientsPer100g: grams != null && grams > 0 ? perServing.scale(100 / grams).rounded() : null,
    ingredients: (d['ingredients'] as List? ?? []).whereType<String>().toList(),
    imageId: null,
  );
}

/// users/{uid}/recipes/{id} document -> NormalizedFood (1 serving).
NormalizedFood recipeToFood(String id, Map<String, dynamic> d) {
  final servings = d['servings'] is int && (d['servings'] as int) > 0 ? d['servings'] as int : 1;
  final ingredients = (d['ingredients'] as List? ?? [])
      .map((i) => i is String ? i : (i is Map ? '${i['name'] ?? ''}' : ''))
      .where((s) => s.isNotEmpty)
      .toList();
  return NormalizedFood(
    source: FoodSource.recipe,
    refId: id,
    name: (d['name'] as String?) ?? 'My recipe',
    subtitle: 'Makes $servings serving${servings == 1 ? '' : 's'}',
    category: 'Recipe',
    servingSizes: const [ServingSize(label: '1 serving')],
    nutrientsPerServing: Nutrients.fromMap(d['nutrientsPerServing']).rounded(),
    ingredients: ingredients,
    imageId: d['photoId'] as String?,
  );
}
