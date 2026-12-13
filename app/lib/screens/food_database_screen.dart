import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/food_item.dart';
import '../models/meal_entry.dart';
import '../providers/daily_log_provider.dart';
import '../providers/food_catalog_provider.dart';
import '../providers/food_filter_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/app_search_bar.dart';
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/food_list_tile.dart';
import '../widgets/section_header.dart';
import '../widgets/segmented_toggle.dart';

/// Food Database: Firestore Pinoy catalog search, category & nutrition filters,
/// user's custom foods ("My foods"), persisted Favorites, and Recent foods.
class FoodDatabaseScreen extends StatefulWidget {
  const FoodDatabaseScreen({super.key, this.mealType});

  /// Meal to log into (e.g. snack, from "+ Add a snack"). Null means
  /// guess from the time of day.
  final MealType? mealType;

  @override
  State<FoodDatabaseScreen> createState() => _FoodDatabaseScreenState();
}

class _FoodDatabaseScreenState extends State<FoodDatabaseScreen> {
  // Read once: the query parameter is lost when a details page is opened
  // on top of this screen.
  late final MealType? _mealType = widget.mealType;

  Future<void> _quickAdd(FoodItem food) async {
    final log = context.read<DailyLogProvider>();
    final diaryDate = context.read<FoodFilterProvider>().diaryDate;
    final catalog = context.read<FoodCatalogProvider>();

    final entry = await log.addFoodAsync(
      food,
      type: _mealType,
      date: diaryDate,
    );
    if (!mounted) return;
    if (entry == null) {
      showAppSnackBar(
        context,
        log.lastError ?? 'Could not save meal. Please try again.',
      );
      return;
    }

    unawaited(catalog.refreshRecents());
    showAppSnackBar(
      context,
      'Added ${food.name} to ${entry.type.label.toLowerCase()} · ${Formatters.number(entry.calories)} kcal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<FoodCatalogProvider>();
    final tab = catalog.activeTab;

    final List<FoodItem> foods = switch (tab) {
      FoodDbTab.catalog => catalog.visibleCatalogItems,
      FoodDbTab.myFoods => catalog.visibleCustomFoods,
      FoodDbTab.favorites => catalog.visibleFavorites,
      FoodDbTab.recent => catalog.visibleRecentFoods,
    };

    final sectionLabel = switch (tab) {
      FoodDbTab.catalog =>
        catalog.query.isNotEmpty
            ? 'Search results'
            : (catalog.selectedCategory != null
                ? catalog.selectedCategory!
                : 'Popular Filipino dishes'),
      FoodDbTab.myFoods => 'My custom foods (${foods.length})',
      FoodDbTab.favorites => 'Saved favorites (${foods.length})',
      FoodDbTab.recent => 'Recently logged',
    };

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          Row(
            children: [
              const AppBackButton(fallbackLocation: AppRoutes.foodLog),
              const SizedBox(width: 4),
              Expanded(
                child: PageHeader(
                  title: 'Food Database',
                  subtitle: 'Local flavors. Better choices.',
                  trailing: TextButton.icon(
                    onPressed: () => context.go(AppRoutes.addCustomFood),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      minimumSize: const Size(0, 34),
                    ),
                    icon: const Icon(Icons.add_rounded, size: 18),
                    label: Text(
                      'Custom',
                      style: AppTextStyles.caption.copyWith(
                        color: AppColors.accent,
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          SegmentedToggle<FoodDbTab>(
            options: FoodDbTab.values,
            selected: tab,
            labelBuilder: (t) => t.label,
            onChanged: catalog.setActiveTab,
          ),
          const SizedBox(height: 12),
          AppSearchBar(
            hintText: tab == FoodDbTab.myFoods
                ? 'Search your custom foods'
                : 'Search Filipino dishes',
            initialValue: catalog.query,
            onChanged: catalog.setQuery,
          ),
          const SizedBox(height: 10),
          FilterChipRow<FoodDbFilter>(
            options: FoodDbFilter.values,
            selected: catalog.macroFilter,
            labelBuilder: (f) => f.label,
            onSelected: catalog.setMacroFilter,
          ),
          if (tab == FoodDbTab.catalog) ...[
            const SizedBox(height: 8),
            FilterChipRow<String?>(
              options: [null, ...catalog.categories],
              selected: catalog.selectedCategory,
              labelBuilder: (c) => c ?? 'All categories',
              onSelected: catalog.setCategory,
            ),
          ],
          const SizedBox(height: 18),
          Text(sectionLabel, style: AppTextStyles.sectionTitle),
          const SizedBox(height: 10),
          if (tab == FoodDbTab.catalog && catalog.isLoadingCatalog)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 40),
              child: Center(
                child: CircularProgressIndicator(color: AppColors.primary),
              ),
            )
          else if (tab == FoodDbTab.catalog && catalog.catalogError != null)
            AppCard(
              child: Column(
                children: [
                  const Icon(
                    Icons.cloud_off_rounded,
                    size: 32,
                    color: AppColors.error,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    catalog.catalogError!,
                    style: AppTextStyles.subtitle,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  SecondaryButton(
                    label: 'Retry',
                    icon: Icons.refresh_rounded,
                    height: 42,
                    onPressed: () => catalog.loadCatalog(reset: true),
                  ),
                ],
              ),
            )
          else if (foods.isEmpty)
            _buildEmptyState(context, tab, catalog.query.isNotEmpty)
          else ...[
            for (final food in foods)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FoodListTile(
                  food: food,
                  onTap: () => context.go(
                    AppRoutes.databaseFoodDetails(
                      food.id,
                      source: food.source,
                      mealType: _mealType,
                    ),
                  ),
                  onAdd: () => _quickAdd(food),
                  onEdit: tab == FoodDbTab.myFoods
                      ? () => context.go(AppRoutes.editCustomFood(food.id))
                      : null,
                ),
              ),
            if (tab == FoodDbTab.catalog && catalog.hasMoreCatalog)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Center(
                  child: SecondaryButton(
                    label: catalog.isLoadingMore
                        ? 'Loading...'
                        : 'Load more dishes',
                    height: 42,
                    onPressed:
                        catalog.isLoadingMore ? null : catalog.loadMoreCatalog,
                  ),
                ),
              ),
          ],
          const SizedBox(height: 4),
          Text(
            'Nutrition estimates per serving',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, FoodDbTab tab, bool hasQuery) {
    if (tab == FoodDbTab.myFoods && !hasQuery) {
      return Column(
        children: [
          const EmptyState(
            icon: Icons.restaurant_outlined,
            title: 'No custom foods yet',
            message: 'Add your own homemade dishes, snacks, or packaged foods.',
          ),
          const SizedBox(height: 8),
          PrimaryButton(
            label: 'Add custom food',
            icon: Icons.add_rounded,
            height: 44,
            onPressed: () => context.go(AppRoutes.addCustomFood),
          ),
        ],
      );
    }
    return switch (tab) {
      FoodDbTab.favorites => const EmptyState(
          icon: Icons.favorite_border_rounded,
          title: 'No favorites yet',
          message: 'Tap the heart on any food details page to save it here.',
        ),
      FoodDbTab.recent => const EmptyState(
          icon: Icons.history_rounded,
          title: 'No recent foods',
          message: 'Foods you log will appear here for quick access.',
        ),
      _ => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'No dishes found',
          message: 'Try another search term, filter, or add a custom food.',
        ),
    };
  }
}
