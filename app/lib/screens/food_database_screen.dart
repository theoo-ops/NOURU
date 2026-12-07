import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_theme.dart';
import '../data/mock_data.dart';
import '../models/food_item.dart';
import '../models/meal_entry.dart';
import '../providers/daily_log_provider.dart';
import '../providers/food_filter_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/app_search_bar.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/food_list_tile.dart';
import '../widgets/section_header.dart';

/// Pinoy Food Database: live search, filter chips and "+" to log a dish.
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

  void _add(FoodItem food) {
    final entry = context.read<DailyLogProvider>().addFood(food, type: _mealType);
    showAppSnackBar(
      context,
      'Added ${food.name} to ${entry.type.label.toLowerCase()} · ${Formatters.number(entry.calories)} kcal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final filter = context.watch<FoodFilterProvider>();
    final foods = filter.filterFoods(MockData.pinoyFoods);

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          const PageHeader(
            title: 'Pinoy Food Database',
            subtitle: 'Local flavors. Better choices.',
          ),
          const SizedBox(height: 16),
          AppSearchBar(
            hintText: 'Search Filipino dishes',
            initialValue: filter.dbQuery,
            onChanged: filter.setDbQuery,
          ),
          const SizedBox(height: 12),
          FilterChipRow<FoodDbFilter>(
            options: FoodDbFilter.values,
            selected: filter.dbFilter,
            labelBuilder: (f) => f.label,
            onSelected: filter.setDbFilter,
          ),
          const SizedBox(height: 20),
          Text('Popular in your kitchen', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 10),
          if (foods.isEmpty)
            const EmptyState(
              icon: Icons.search_off_rounded,
              title: 'No dishes found',
              message: 'Try another name or filter.',
            )
          else
            for (final food in foods)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FoodListTile(
                  food: food,
                  onTap: () => context.go(AppRoutes.databaseFoodDetails(food.id)),
                  onAdd: () => _add(food),
                ),
              ),
          const SizedBox(height: 4),
          Text(
            'Nutrition estimates per serving',
            style: AppTextStyles.caption,
          ),
        ],
      ),
    );
  }
}
