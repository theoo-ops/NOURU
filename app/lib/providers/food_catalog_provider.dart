import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;

import '../data/mock_data.dart';
import '../models/food_item.dart';
import 'food_filter_provider.dart';

/// Top-level tabs on the Food Database screen.
enum FoodDbTab {
  catalog('Pinoy DB'),
  myFoods('My foods'),
  favorites('Favorites'),
  recent('Recent');

  const FoodDbTab(this.label);
  final String label;
}

/// Manages the shared Pinoy food catalog (`foods/`), the user's custom foods
/// (`users/{uid}/customFoods/`), favorites (`users/{uid}/favorites/`), and
/// recent foods (`users/{uid}/recentFoods/`).
class FoodCatalogProvider extends ChangeNotifier {
  FoodCatalogProvider({this.useFirestore = false}) {
    if (!useFirestore) {
      _catalogItems.addAll(MockData.pinoyFoods);
    }
  }

  final bool useFirestore;

  final List<FoodItem> _catalogItems = [];
  final List<backend.CustomFood> _customFoods = [];
  final List<backend.FavoriteFood> _favorites = [];
  final List<FoodItem> _recentFoods = [];
  final Map<String, FoodItem> _detailsCache = {};

  StreamSubscription<List<backend.CustomFood>>? _customSub;
  StreamSubscription<List<backend.FavoriteFood>>? _favoritesSub;
  Timer? _searchDebounce;

  String? _userId;
  FoodDbTab _activeTab = FoodDbTab.catalog;
  String _query = '';
  String? _selectedCategory;
  FoodDbFilter _macroFilter = FoodDbFilter.all;

  backend.SearchCursor? _nextCursor;
  bool _isLoadingCatalog = false;
  bool _isLoadingMore = false;
  String? _catalogError;
  String? _actionError;
int _catalogRequestId = 0;
int _recentRequestId = 0;
int _userGeneration = 0;
int _localCustomId = 0;
  bool _disposed = false;

  FoodDbTab get activeTab => _activeTab;
  String get query => _query;
  String? get selectedCategory => _selectedCategory;
  FoodDbFilter get macroFilter => _macroFilter;
  bool get isLoadingCatalog => _isLoadingCatalog;
  bool get isLoadingMore => _isLoadingMore;
  bool get hasMoreCatalog => _nextCursor != null;
  String? get catalogError => _catalogError;
  String? get actionError => _actionError;

  List<String> get categories => backend.pinoyFoodCategories;
  List<backend.CustomFood> get customFoods => List.unmodifiable(_customFoods);
  List<backend.FavoriteFood> get favorites => List.unmodifiable(_favorites);
  List<FoodItem> get recentFoods => List.unmodifiable(_recentFoods);

  Set<String> get favoriteIds => {for (final f in _favorites) f.refId};
  bool isFavorite(String refId) => _favorites.any((f) => f.refId == refId);

  /// Visible Pinoy catalog items after applying nutrition filter (and 1-char local search).
  List<FoodItem> get visibleCatalogItems {
    final normalized = _query.trim().toLowerCase();
    return _catalogItems.where((food) {
      if (!_macroFilter.accepts(food)) return false;
      if (normalized.isNotEmpty && !useFirestore) {
        if (!food.matches(normalized)) return false;
      } else if (normalized.length == 1 && !food.matches(normalized)) {
        return false;
      }
      if (!useFirestore && _selectedCategory != null) {
        if (food.category.toLowerCase() != _selectedCategory!.toLowerCase()) {
          return false;
        }
      }
      return true;
    }).toList();
  }

  /// Visible custom foods filtered by current search query and nutrition chip.
  List<FoodItem> get visibleCustomFoods {
    final normalized = _query.trim().toLowerCase();
    return _customFoods
        .map(fromCustomFood)
        .where((f) => f.matches(normalized) && _macroFilter.accepts(f))
        .toList();
  }

  /// Visible favorite foods filtered by current search query and nutrition chip.
  List<FoodItem> get visibleFavorites {
    final normalized = _query.trim().toLowerCase();
    return _favorites
        .map(fromFavoriteFood)
        .where((f) => f.matches(normalized) && _macroFilter.accepts(f))
        .toList();
  }

  /// Visible recent foods filtered by current search query and nutrition chip.
  List<FoodItem> get visibleRecentFoods {
    final normalized = _query.trim().toLowerCase();
    return _recentFoods
        .where((f) => f.matches(normalized) && _macroFilter.accepts(f))
        .toList();
  }

void syncUser(String? uid) {
  if (_disposed || _userId == uid) return;

  _catalogRequestId++;
  _recentRequestId++;
  final generation = ++_userGeneration;

  _userId = uid;
  _isLoadingCatalog = false;
  _isLoadingMore = false;

  _customSub?.cancel();
  _customSub = null;

  _favoritesSub?.cancel();
  _favoritesSub = null;

  _searchDebounce?.cancel();

  _customFoods.clear();
  _favorites.clear();
  _recentFoods.clear();
  _detailsCache.clear();

  _catalogError = null;
  _actionError = null;
  _nextCursor = null;

  if (!useFirestore) {
    _catalogItems
      ..clear()
      ..addAll(MockData.pinoyFoods);

    _notifyAsync();
    return;
  }

  _catalogItems.clear();

  if (uid == null) {
    _notifyAsync();
    return;
  }

  _customSub = backend.CustomFoodService().watchCustomFoods().listen(
    (foods) {
      if (_disposed ||
          _userId != uid ||
          generation != _userGeneration) {
        return;
      }

      _customFoods
        ..clear()
        ..addAll(foods);

      for (final food in foods) {
        if (food.id != null) {
          _detailsCache['custom:${food.id}'] = fromCustomFood(food);
        }
      }

      notifyListeners();
    },
    onError: (Object error) {
      if (!_disposed &&
          _userId == uid &&
          generation == _userGeneration) {
        debugPrint('customFoods stream error: $error');
      }
    },
  );

  _favoritesSub = backend.FavoritesService().watchFavorites().listen(
    (favs) {
      if (_disposed ||
          _userId != uid ||
          generation != _userGeneration) {
        return;
      }

      _favorites
        ..clear()
        ..addAll(favs);

      notifyListeners();
    },
    onError: (Object error) {
      if (!_disposed &&
          _userId == uid &&
          generation == _userGeneration) {
        debugPrint('favorites stream error: $error');
      }
    },
  );

  unawaited(loadCatalog(reset: true));
  unawaited(refreshRecents());
}

  void setActiveTab(FoodDbTab tab) {
    if (_activeTab == tab) return;
    _activeTab = tab;
    if (tab == FoodDbTab.recent && useFirestore && _userId != null) {
      unawaited(refreshRecents());
    }
    notifyListeners();
  }

  void setQuery(String raw) {
    final next = raw.trim();
    if (next == _query) return;
    _query = next;
    notifyListeners();

    if (!useFirestore || _userId == null) return;
    _searchDebounce?.cancel();
    if (next.length == 1) {
      // Wait for 2nd character before hitting Firestore keywords index.
      return;
    }
    final generation = _userGeneration;
    final uid = _userId;

    _searchDebounce = Timer(const Duration(milliseconds: 280), () {
      if (!_disposed &&
          generation == _userGeneration &&
          uid == _userId) {
        unawaited(loadCatalog(reset: true));
      }
    });
  }

  void setCategory(String? category) {
    if (_selectedCategory == category) return;
    _selectedCategory = category;
    notifyListeners();
    if (useFirestore && _userId != null) {
      unawaited(loadCatalog(reset: true));
    }
  }

  void setMacroFilter(FoodDbFilter filter) {
    if (_macroFilter == filter) return;
    _macroFilter = filter;
    notifyListeners();
  }

  void clearActionError() {
    if (_actionError == null) return;
    _actionError = null;
    notifyListeners();
  }

  Future<void> loadCatalog({bool reset = true}) async {
    if (!useFirestore || _userId == null) return;
    if (reset) {
      _nextCursor = null;
      _isLoadingCatalog = true;
      _catalogError = null;
      notifyListeners();
    } else {
      if (_isLoadingMore || _nextCursor == null) return;
      _isLoadingMore = true;
      notifyListeners();
    }

    final reqId = ++_catalogRequestId;
    try {
      final q = _query.length >= 2 ? _query : '';
      final page = await backend.FoodSearchService().search(
        q,
        scope: backend.SearchScope.pinoy,
        category: _selectedCategory,
        pageSize: 25,
        cursor: reset ? null : _nextCursor,
      );
      if (_disposed || reqId != _catalogRequestId) return;

      final mapped = page.items.map(fromSearchItem).toList();
      if (reset) {
        _catalogItems
          ..clear()
          ..addAll(mapped);
      } else {
        _catalogItems.addAll(mapped);
      }
      _nextCursor = page.next;
      _catalogError = null;
    } catch (e) {
      if (_disposed || reqId != _catalogRequestId) return;
      debugPrint('Food catalog load error: $e');
      _catalogError = 'Could not load the food database. Check your connection and try again.';
    } finally {
      if (!_disposed && reqId == _catalogRequestId) {
        _isLoadingCatalog = false;
        _isLoadingMore = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMoreCatalog() => loadCatalog(reset: false);

 Future<void> refreshRecents() async {
   final uid = _userId;

   if (!useFirestore || uid == null || _disposed) return;

   final generation = _userGeneration;
   final requestId = ++_recentRequestId;

   try {
     final rows = await backend.FoodLogService().recentFoods(limit: 20);

     if (_disposed ||
         _userId != uid ||
         generation != _userGeneration ||
         requestId != _recentRequestId) {
       return;
     }

     _recentFoods
       ..clear()
       ..addAll(
         rows.map(
           (r) => FoodItem(
             id: r.refId,
             source: r.source.name,
             name: r.name,
             category: r.source == backend.FoodSource.custom
                 ? 'Custom'
                 : 'Recent',
             description: '',
             servingLabel:
                 r.servingUnit.isEmpty ? '1 serving' : r.servingUnit,
             servingGrams: 0,
             calories: r.perUnit.calories.round(),
             protein: r.perUnit.protein.round(),
             carbs: r.perUnit.carbs.round(),
             fat: r.perUnit.fat.round(),
             fiber: r.perUnit.fiber,
             sugar: r.perUnit.sugar,
             sodium: r.perUnit.sodium,
             ingredients: '',
             imagePath: MockData.imageAssetFor(r.refId),
           ),
         ),
       );

     notifyListeners();
   } catch (error) {
     if (!_disposed &&
         _userId == uid &&
         generation == _userGeneration &&
         requestId == _recentRequestId) {
       debugPrint('Recent foods load error: $error');
     }
   }
 }
  /// Synchronously returns a cached or local match if available (instant paint).
  FoodItem? peekFood(String id, {String source = 'pinoy'}) {
    final cached = _detailsCache['$source:$id'];
    if (cached != null) return cached;

    if (source == 'custom') {
      final match = _customFoods.where((c) => c.id == id);
      if (match.isNotEmpty) return fromCustomFood(match.first);
    }
    for (final item in _catalogItems) {
      if (item.id == id) return item;
    }
    final customAny = _customFoods.where((c) => c.id == id);
    if (customAny.isNotEmpty) return fromCustomFood(customAny.first);

    return MockData.foodById(id);
  }

  /// Loads full food details (with serving sizes & ingredients) from Firestore.
  Future<FoodItem?> loadFoodDetails(
    String id, {
    String source = 'pinoy',
  }) async {
    if (!useFirestore) {
      return peekFood(id, source: source);
    }

    final uid = _userId;
    final generation = _userGeneration;

    final key = '$source:$id';

    if (_detailsCache.containsKey(key)) {
      return _detailsCache[key];
    }

    final service = backend.FoodSearchService();
    final primary = backend.foodSourceFrom(source);

    bool isCurrent() {
      return !_disposed &&
          _userId == uid &&
          _userGeneration == generation;
    }

    try {
      final details = await service.getFoodDetails(primary, id);

      if (!isCurrent()) return null;

      final item = fromNormalizedFood(details.food);
      _detailsCache['${item.source}:${item.id}'] = item;

      return item;
    } on backend.FoodNotFoundException {
      if (!isCurrent()) return null;

      if (primary != backend.FoodSource.custom) {
        try {
          final custom = await service.getFoodDetails(
            backend.FoodSource.custom,
            id,
          );

          if (!isCurrent()) return null;

          final item = fromNormalizedFood(custom.food);
          _detailsCache['custom:${item.id}'] = item;

          return item;
        } on backend.FoodNotFoundException {
          if (!isCurrent()) return null;
          return MockData.foodById(id);
        }
      }

      return null;
    } catch (error) {
      if (!isCurrent()) return null;

      debugPrint('loadFoodDetails error ($source:$id): $error');
      return peekFood(id, source: source);
    }
  }
  Future<backend.CustomFood?> createCustomFood(backend.CustomFood food) async {
    _actionError = null;
    if (!useFirestore) {
      final created = food.copyWith(
        id: 'custom-${++_localCustomId}',
        createdAt: DateTime.now(),
        updatedAt: DateTime.now(),
      );
      _customFoods.insert(0, created);
      _detailsCache['custom:${created.id}'] = fromCustomFood(created);
      notifyListeners();
      return created;
    }

    try {
      final id = await backend.CustomFoodService().createCustomFood(food);
      final created = food.copyWith(id: id);
      _detailsCache['custom:$id'] = fromCustomFood(created);
      return created;
    } catch (e) {
      debugPrint('createCustomFood failed: $e');
      _actionError = 'Could not save custom food. Please check the fields and try again.';
      notifyListeners();
      return null;
    }
  }

  Future<bool> updateCustomFood(String id, backend.CustomFood food) async {
    _actionError = null;
    if (!useFirestore) {
      final idx = _customFoods.indexWhere((f) => f.id == id);
      if (idx == -1) return false;
      final updated = food.copyWith(id: id, updatedAt: DateTime.now());
      _customFoods[idx] = updated;
      _detailsCache['custom:$id'] = fromCustomFood(updated);
      notifyListeners();
      return true;
    }

    try {
      await backend.CustomFoodService().updateCustomFood(id, food);
      _detailsCache['custom:$id'] = fromCustomFood(food.copyWith(id: id));
      return true;
    } catch (e) {
      debugPrint('updateCustomFood failed: $e');
      _actionError = 'Could not update custom food. Please try again.';
      notifyListeners();
      return false;
    }
  }

  Future<bool> deleteCustomFood(String id) async {
    _actionError = null;
    if (!useFirestore) {
      _customFoods.removeWhere((f) => f.id == id);
      _detailsCache.remove('custom:$id');
      notifyListeners();
      return true;
    }

    try {
      await backend.CustomFoodService().deleteCustomFood(id);
      _detailsCache.remove('custom:$id');
      return true;
    } catch (e) {
      debugPrint('deleteCustomFood failed: $e');
      _actionError = 'Could not delete custom food. Please try again.';
      notifyListeners();
      return false;
    }
  }

  /// Toggles favorite status for [food]. Returns the new favorite state,
  /// or null if the Firestore write failed.
  Future<bool?> toggleFavorite(FoodItem food) async {
    _actionError = null;
    final currentlyFav = isFavorite(food.id);

    if (!useFirestore) {
      if (currentlyFav) {
        _favorites.removeWhere((f) => f.refId == food.id);
      } else {
        _favorites.insert(
          0,
          backend.FavoriteFood(
            refId: food.id,
            source: backend.foodSourceFrom(food.source),
            name: food.name,
            servingLabel: food.servingLabel,
            nutrients: backend.Nutrients(
              calories: food.calories.toDouble(),
              protein: food.protein.toDouble(),
              carbs: food.carbs.toDouble(),
              fat: food.fat.toDouble(),
              fiber: food.fiber,
              sugar: food.sugar,
              sodium: food.sodium,
            ),
            addedAt: DateTime.now(),
          ),
        );
      }
      notifyListeners();
      return !currentlyFav;
    }

    final service = backend.FavoritesService();
    try {
      if (currentlyFav) {
        await service.removeFavorite(food.id);
      } else {
        await service.addFavorite(
          refId: food.id,
          source: backend.foodSourceFrom(food.source),
          name: food.name,
          servingLabel: food.servingLabel,
          nutrients: backend.Nutrients(
            calories: food.calories.toDouble(),
            protein: food.protein.toDouble(),
            carbs: food.carbs.toDouble(),
            fat: food.fat.toDouble(),
            fiber: food.fiber,
            sugar: food.sugar,
            sodium: food.sodium,
          ),
        );
      }
      return !currentlyFav;
    } catch (e) {
      debugPrint('toggleFavorite failed: $e');
      _actionError = 'Could not update favorites. Please try again.';
      notifyListeners();
      return null;
    }
  }

  static FoodItem fromSearchItem(backend.FoodSearchItem item) {
    final grams = item.serving.grams?.round() ?? 0;
    return FoodItem(
      id: item.refId,
      source: item.source.name,
      name: item.name,
      category: item.subtitle ?? 'Filipino dish',
      description: item.subtitle ?? '',
      servingLabel: item.serving.label,
      servingGrams: grams,
      calories: item.nutrients.calories.round(),
      protein: item.nutrients.protein.round(),
      carbs: item.nutrients.carbs.round(),
      fat: item.nutrients.fat.round(),
      fiber: item.nutrients.fiber,
      sugar: item.nutrients.sugar,
      sodium: item.nutrients.sodium,
      ingredients: '',
      imagePath: MockData.imageAssetFor(item.refId),
      servingOptions: [
        FoodServingOption(label: item.serving.label, grams: item.serving.grams),
      ],
    );
  }

  static FoodItem fromNormalizedFood(backend.NormalizedFood food) {
    final def = food.defaultServing;
    final n = food.nutrientsPerServing;
    return FoodItem(
      id: food.refId,
      source: food.source.name,
      name: food.name,
      category: food.category ?? 'Filipino dish',
      description: food.subtitle ?? '',
      servingLabel: def.label,
      servingGrams: def.grams?.round() ?? 0,
      calories: n.calories.round(),
      protein: n.protein.round(),
      carbs: n.carbs.round(),
      fat: n.fat.round(),
      fiber: n.fiber,
      sugar: n.sugar,
      sodium: n.sodium,
      ingredients: food.ingredients.join(', '),
      imagePath: MockData.imageAssetFor(food.refId),
      servingOptions: food.servingSizes
          .map((s) => FoodServingOption(label: s.label, grams: s.grams))
          .toList(),
    );
  }

  static FoodItem fromCustomFood(backend.CustomFood food) =>
      fromNormalizedFood(food.toNormalizedFood());

  static FoodItem fromFavoriteFood(backend.FavoriteFood fav) {
    final n = fav.nutrients;
    return FoodItem(
      id: fav.refId,
      source: fav.source.name,
      name: fav.name,
      category: fav.source == backend.FoodSource.custom ? 'Custom' : 'Favorite',
      description: '',
      servingLabel: (fav.servingLabel != null && fav.servingLabel!.isNotEmpty)
          ? fav.servingLabel!
          : '1 serving',
      servingGrams: 0,
      calories: n.calories.round(),
      protein: n.protein.round(),
      carbs: n.carbs.round(),
      fat: n.fat.round(),
      fiber: n.fiber,
      sugar: n.sugar,
      sodium: n.sodium,
      ingredients: '',
      imagePath: MockData.imageAssetFor(fav.refId),
    );
  }

  void _notifyAsync() {
    Future<void>.microtask(() {
      if (!_disposed) notifyListeners();
    });
  }

  /// The user's custom food with [id], or null if it isn't loaded.
  backend.CustomFood? customFoodById(String id) {
    for (final f in _customFoods) {
      if (f.id == id) return f;
    }
    return null;
  }

  @override
  void dispose() {
    _disposed = true;

    _userGeneration++;
    _catalogRequestId++;
    _recentRequestId++;

    _searchDebounce?.cancel();
    _customSub?.cancel();
    _favoritesSub?.cancel();

    super.dispose();
  }
}
