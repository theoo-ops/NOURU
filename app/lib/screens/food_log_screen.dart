import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/meal_entry.dart';
import '../providers/daily_log_provider.dart';
import '../providers/food_filter_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/app_search_bar.dart';
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/meal_list_tile.dart';
import '../widgets/section_header.dart';

/// Food log & meals: search, quick actions and the meal diary.
class FoodLogScreen extends StatelessWidget {
  const FoodLogScreen({super.key});

  static const List<MealType?> _mealFilters = [
    null, // All
    MealType.breakfast,
    MealType.lunch,
    MealType.dinner,
  ];

  @override
  Widget build(BuildContext context) {
    final filter = context.watch<FoodFilterProvider>();
    final entries = context.watch<DailyLogProvider>().entriesOn(
          filter.diaryDate,
          type: filter.mealFilter,
        );

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          const PageHeader(
            title: 'Food log & meals',
            subtitle: 'A mindful bite, a healthier you.',
          ),
          const SizedBox(height: 16),
          // Opens the Pinoy Food Database, where the search happens.
          AppSearchBar(
            hintText: 'Search foods, meals or recipes',
            readOnly: true,
            onTap: () => context.go(AppRoutes.foodDatabase),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Create recipe',
                  icon: Icons.add_rounded,
                  onPressed: () => showPlaceholderSheet(
                    context,
                    title: 'Create recipe',
                    message:
                        "The recipe builder is coming soon. You'll be able to combine ingredients and save your own Filipino dishes.",
                    icon: Icons.menu_book_outlined,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(
                  label: 'Scan meal',
                  icon: Icons.center_focus_weak_rounded,
                  onPressed: () => showPlaceholderDialog(
                    context,
                    title: 'Scan meal',
                    message:
                        "Meal scanning isn't part of this prototype yet. In the full app, you'll point your camera at your plate and NOURU will estimate its nutrients.",
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _DiaryHeader(filter: filter),
          const SizedBox(height: 10),
          FilterChipRow<MealType?>(
            options: _mealFilters,
            selected: filter.mealFilter,
            labelBuilder: (type) => type?.label ?? 'All',
            onSelected: filter.setMealFilter,
          ),
          const SizedBox(height: 12),
          if (entries.isEmpty)
            EmptyState(
              icon: Icons.restaurant_menu_rounded,
              title: filter.mealFilter == null
                  ? 'No meals logged'
                  : 'No ${filter.mealFilter!.label.toLowerCase()} logged',
              message: 'Search the Pinoy Food Database to log a dish.',
            )
          else
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MealListTile(
                  entry: entry,
                  onTap: () => context.go(AppRoutes.foodDetails(entry.food.id)),
                ),
              ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.go(AppRoutes.foodDatabaseFor(MealType.snack)),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(
                '+ Add a snack',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// "Your meal diary", the selected date, and previous/next day arrows.
class _DiaryHeader extends StatelessWidget {
  const _DiaryHeader({required this.filter});

  final FoodFilterProvider filter;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Your meal diary', style: AppTextStyles.sectionTitle),
              const SizedBox(height: 2),
              Text(
                Formatters.diaryDate(filter.diaryDate, DateTime.now()),
                style: AppTextStyles.caption,
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: 'Previous day',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_left_rounded),
          color: AppColors.textPrimary,
          onPressed: filter.previousDay,
        ),
        IconButton(
          tooltip: 'Next day',
          visualDensity: VisualDensity.compact,
          icon: const Icon(Icons.chevron_right_rounded),
          color: AppColors.textPrimary,
          onPressed: filter.canGoForward ? filter.nextDay : null,
        ),
      ],
    );
  }
}
