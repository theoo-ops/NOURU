import 'dart:async';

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
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/app_search_bar.dart';
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/macro_summary_row.dart';
import '../widgets/meal_list_tile.dart';
import '../widgets/section_header.dart';

/// Food log & meals: search, custom food shortcut, date-filtered meal diary,
/// and inline edit / swipe-to-delete with Undo.
class FoodLogScreen extends StatelessWidget {
  const FoodLogScreen({super.key});

  static const List<MealType?> _mealFilters = [
    null, // All
    MealType.breakfast,
    MealType.lunch,
    MealType.dinner,
    MealType.snack,
  ];

  Future<void> _deleteWithUndo(BuildContext context, MealEntry entry) async {
    final log = context.read<DailyLogProvider>();
    final ok = await log.deleteEntry(entry);
    if (!context.mounted) return;
    if (!ok) {
      showAppSnackBar(
        context,
        log.lastError ?? 'Could not delete meal. Please try again.',
      );
      return;
    }
    showAppSnackBar(
      context,
      'Deleted ${entry.food.name}.',
      duration: const Duration(seconds: 4),
      action: SnackBarAction(
        label: 'Undo',
        textColor: AppColors.blush,
        onPressed: () {
          unawaited(log.restoreEntry(entry));
        },
      ),
    );
  }

  Future<void> _openEditSheet(BuildContext context, MealEntry entry) async {
    final result = await showModalBottomSheet<_EditSheetResult>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      builder: (_) => _EditMealEntrySheet(entry: entry),
    );
    if (result == null || !context.mounted) return;

    final log = context.read<DailyLogProvider>();
    if (result.deleteRequested) {
      await _deleteWithUndo(context, entry);
      return;
    }
    if (result.viewDetailsRequested) {
      context.go(
        AppRoutes.foodDetails(
          entry.foodRefId ?? entry.food.id,
          source: entry.effectiveSource,
        ),
      );
      return;
    }

    final ok = await log.updateEntry(
      entry,
      type: result.mealType,
      date: result.date,
      servings: result.servings,
    );
    if (!context.mounted) return;
    if (ok) {
      showAppSnackBar(context, 'Updated ${entry.food.name}.');
    } else {
      showAppSnackBar(
        context,
        log.lastError ?? 'Could not update meal. Please try again.',
      );
    }
  }

  Future<void> _pickDiaryDate(
    BuildContext context,
    FoodFilterProvider filter,
  ) async {
    final today = Formatters.dateOnly(DateTime.now());
    final first = DateTime(today.year, today.month, today.day - 365);
    final picked = await showDatePicker(
      context: context,
      initialDate: filter.diaryDate.isAfter(today) ? today : filter.diaryDate,
      firstDate: first,
      lastDate: today,
    );
    if (picked != null) {
      filter.setDiaryDate(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final filter = context.watch<FoodFilterProvider>();
    final log = context.watch<DailyLogProvider>();
    final entries = log.entriesOn(
      filter.diaryDate,
      type: filter.mealFilter,
    );
    final dayTotals = log.totalsOn(filter.diaryDate);

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          const PageHeader(
            title: 'Food log & meals',
            subtitle: 'A mindful bite, a healthier you.',
          ),
          const SizedBox(height: 16),
          AppSearchBar(
            hintText: 'Search Pinoy dishes or custom foods',
            readOnly: true,
            onTap: () => context.go(AppRoutes.foodDatabase),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: PrimaryButton(
                  label: 'Add custom food',
                  icon: Icons.add_rounded,
                  onPressed: () => context.go(AppRoutes.addCustomFood),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: SecondaryButton(
                  label: 'Food database',
                  icon: Icons.restaurant_menu_rounded,
                  onPressed: () => context.go(AppRoutes.foodDatabase),
                ),
              ),
            ],
          ),
          const SizedBox(height: 22),
          _DiaryHeader(
            filter: filter,
            dayCalories: dayTotals.calories,
            onPickDate: () => _pickDiaryDate(context, filter),
          ),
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
              message: 'Search the Food Database or add a custom food to log.',
            )
          else
            for (final entry in entries)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Dismissible(
                  key: ValueKey('meal-${entry.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      borderRadius: BorderRadius.circular(AppRadius.card),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      color: Colors.white,
                    ),
                  ),
                  confirmDismiss: (_) async {
                    await _deleteWithUndo(context, entry);
                    // Wait for the provider stream / state update to remove it.
                    return false;
                  },
                  child: MealListTile(
                    entry: entry,
                    onTap: () => _openEditSheet(context, entry),
                  ),
                ),
              ),
          if (entries.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                'Tap a meal to edit quantity, category, or date · swipe left to delete',
                style: AppTextStyles.caption,
              ),
            ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: () => context.go(
                AppRoutes.foodDatabaseFor(filter.mealFilter ?? MealType.snack),
              ),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                padding: const EdgeInsets.symmetric(horizontal: 4),
              ),
              child: Text(
                filter.mealFilter == null
                    ? '+ Add a snack'
                    : '+ Add ${filter.mealFilter!.label.toLowerCase()}',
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

/// "Your meal diary", tappable date + day kcal summary, and prev/next arrows.
class _DiaryHeader extends StatelessWidget {
  const _DiaryHeader({
    required this.filter,
    required this.dayCalories,
    required this.onPickDate,
  });

  final FoodFilterProvider filter;
  final double dayCalories;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final dateLabel = Formatters.diaryDate(filter.diaryDate, DateTime.now());
    final subtitle = dayCalories > 0
        ? '$dateLabel · ${Formatters.number(dayCalories)} kcal'
        : dateLabel;

    return Row(
      children: [
        Expanded(
          child: InkWell(
            onTap: onPickDate,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Your meal diary', style: AppTextStyles.sectionTitle),
                  const SizedBox(height: 2),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          subtitle,
                          style: AppTextStyles.caption,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(
                        Icons.calendar_today_outlined,
                        size: 12,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ],
              ),
            ),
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

class _EditSheetResult {
  const _EditSheetResult({
    this.servings,
    this.mealType,
    this.date,
    this.deleteRequested = false,
    this.viewDetailsRequested = false,
  });

  final double? servings;
  final MealType? mealType;
  final DateTime? date;
  final bool deleteRequested;
  final bool viewDetailsRequested;
}

class _EditMealEntrySheet extends StatefulWidget {
  const _EditMealEntrySheet({required this.entry});

  final MealEntry entry;

  @override
  State<_EditMealEntrySheet> createState() => _EditMealEntrySheetState();
}

class _EditMealEntrySheetState extends State<_EditMealEntrySheet> {
  static const List<double> _quickQuantities = [0.5, 1, 1.5, 2];

  late double _servings = widget.entry.servings;
  late MealType _mealType = widget.entry.type;
  late DateTime _date = widget.entry.calendarDate;

  void _step(double delta) {
    final next = ((_servings + delta) * 4).round() / 4.0;
    final clamped = next.clamp(0.25, 100.0).toDouble();
    if (clamped != _servings) setState(() => _servings = clamped);
  }

  Future<void> _pickDate() async {
    final today = Formatters.dateOnly(DateTime.now());
    final first = DateTime(today.year, today.month, today.day - 365);
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isAfter(today) ? today : _date,
      firstDate: first,
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() => _date = Formatters.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final food = widget.entry.food;
    String grams(int perUnit) => '${Formatters.number(perUnit * _servings)} g';

    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Edit logged meal', style: AppTextStyles.overline),
                        const SizedBox(height: 2),
                        Text(
                          food.name,
                          style: AppTextStyles.sectionTitle,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(
                      const _EditSheetResult(viewDetailsRequested: true),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                    ),
                    child: const Text('Details'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              MacroSummaryRow(
                items: [
                  MacroSummaryItem(
                    value: Formatters.number(food.calories * _servings),
                    label: 'kcal',
                    highlight: true,
                  ),
                  MacroSummaryItem(value: grams(food.protein), label: 'Protein'),
                  MacroSummaryItem(value: grams(food.carbs), label: 'Carbs'),
                  MacroSummaryItem(value: grams(food.fat), label: 'Fats'),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Servings (${widget.entry.effectiveServingUnit})',
                      style: AppTextStyles.subtitle,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Decrease servings',
                    visualDensity: VisualDensity.compact,
                    onPressed: _servings > 0.25 ? () => _step(-0.25) : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                  SizedBox(
                    width: 48,
                    child: Text(
                      Formatters.decimal(_servings, maxDigits: 2),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.sectionTitle,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Increase servings',
                    visualDensity: VisualDensity.compact,
                    onPressed: _servings < 100 ? () => _step(0.25) : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FilterChipRow<double>(
                options: _quickQuantities,
                selected: _servings,
                labelBuilder: (q) => '${Formatters.decimal(q)}×',
                onSelected: (q) => setState(() => _servings = q),
              ),
              const SizedBox(height: 14),
              Text('Meal category', style: AppTextStyles.subtitle),
              const SizedBox(height: 8),
              FilterChipRow<MealType>(
                options: MealType.values,
                selected: _mealType,
                labelBuilder: (m) => m.label,
                onSelected: (m) => setState(() => _mealType = m),
              ),
              const SizedBox(height: 12),
              AppCard(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                onTap: _pickDate,
                child: Row(
                  children: [
                    const Icon(
                      Icons.calendar_today_outlined,
                      size: 16,
                      color: AppColors.accent,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text('Log date', style: AppTextStyles.subtitle),
                    ),
                    Text(
                      Formatters.diaryDate(_date, DateTime.now()),
                      style: AppTextStyles.caption.copyWith(
                        fontSize: 12,
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(
                      Icons.chevron_right_rounded,
                      color: AppColors.textMuted,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  TextButton.icon(
                    onPressed: () => Navigator.of(context).pop(
                      const _EditSheetResult(deleteRequested: true),
                    ),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.error,
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    label: const Text('Delete'),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: PrimaryButton(
                      label: 'Save Changes',
                      onPressed: () => Navigator.of(context).pop(
                        _EditSheetResult(
                          servings: _servings,
                          mealType: _mealType,
                          date: _date,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
