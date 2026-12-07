import 'dart:async';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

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
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/filter_chip_row.dart';
import '../widgets/food_image.dart';
import '../widgets/macro_summary_row.dart';

/// Food details: photo, live scaled macros, serving-size picker, 0.25-step
/// quantity stepper, meal-type & date selectors, favorites, and "Add to Daily Log".
class FoodDetailsScreen extends StatefulWidget {
  const FoodDetailsScreen({
    super.key,
    required this.foodId,
    required this.backLocation,
    this.source = 'pinoy',
    this.initialMealType,
  });

  final String foodId;
  final String source;
  final MealType? initialMealType;

  /// Where the back button goes if there is no screen to pop to.
  final String backLocation;

  @override
  State<FoodDetailsScreen> createState() => _FoodDetailsScreenState();
}

class _FoodDetailsScreenState extends State<FoodDetailsScreen> {
  static const List<double> _quickQuantities = [0.5, 1, 1.5, 2];

  FoodItem? _food;
  bool _loading = true;
  bool _saving = false;

  FoodServingOption? _selectedServing;
  double _servings = 1;
  late MealType _mealType;
  late DateTime _selectedDate;

  @override
  void initState() {
    super.initState();
    _mealType = widget.initialMealType ?? MealType.forTime(DateTime.now());
    final catalog = context.read<FoodCatalogProvider>();
    _selectedDate = context.read<FoodFilterProvider>().diaryDate;

    final peeked = catalog.peekFood(widget.foodId, source: widget.source);
    if (peeked != null) {
      _food = peeked;
      _selectedServing = peeked.effectiveServingOptions.first;
    }
    unawaited(_loadDetails());
  }

  Future<void> _loadDetails() async {
    final catalog = context.read<FoodCatalogProvider>();
    final loaded = await catalog.loadFoodDetails(
      widget.foodId,
      source: widget.source,
    );
    if (!mounted) return;
    setState(() {
      _food = loaded ?? _food;
      if (_food != null) {
        final opts = _food!.effectiveServingOptions;
        if (_selectedServing == null || !opts.contains(_selectedServing)) {
          _selectedServing = opts.first;
        }
      }
      _loading = false;
    });
  }

  void _stepQuantity(double delta) {
    final next = ((_servings + delta) * 4).round() / 4.0;
    final clamped = next.clamp(0.25, 100.0).toDouble();
    if (clamped != _servings) setState(() => _servings = clamped);
  }

  Future<void> _pickServingOption(FoodItem food) async {
    final options = food.effectiveServingOptions;
    if (options.length <= 1) return;

    final picked = await showModalBottomSheet<FoodServingOption>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Serving size', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 8),
            for (final option in options)
              ListTile(
                title: Text(option.displayLabel, style: AppTextStyles.body),
                trailing: option == _selectedServing
                    ? const Icon(Icons.check_rounded, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _selectedServing = picked);
  }

  Future<void> _pickDate() async {
    final today = Formatters.dateOnly(DateTime.now());
    final first = DateTime(today.year, today.month, today.day - 365);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isAfter(today) ? today : _selectedDate,
      firstDate: first,
      lastDate: today,
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = Formatters.dateOnly(picked));
    }
  }

  Future<void> _toggleFavorite(FoodItem food) async {
    final catalog = context.read<FoodCatalogProvider>();
    final nextState = await catalog.toggleFavorite(food);
    if (!mounted) return;
    if (nextState == null) {
      showAppSnackBar(
        context,
        catalog.actionError ?? 'Could not update favorites.',
      );
      return;
    }
    showAppSnackBar(
      context,
      nextState ? 'Saved to Favorites.' : 'Removed from Favorites.',
    );
  }

  Future<void> _addToLog(FoodItem food) async {
    if (_saving) return;
    setState(() => _saving = true);

    final log = context.read<DailyLogProvider>();
    final catalog = context.read<FoodCatalogProvider>();
    final entry = await log.addFoodAsync(
      food,
      type: _mealType,
      date: _selectedDate,
      servings: _servings,
      servingOption: _selectedServing,
    );

    if (!mounted) return;
    setState(() => _saving = false);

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
      'Added ${food.name} to ${_mealType.label.toLowerCase()} · ${Formatters.number(entry.calories)} kcal',
    );
    popOr(context, widget.backLocation);
  }

  @override
  Widget build(BuildContext context) {
    final catalog = context.watch<FoodCatalogProvider>();
    final food = _food;
    final isFav = food != null && catalog.isFavorite(food.id);

    return ShellPage(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(
              children: [
                AppBackButton(fallbackLocation: widget.backLocation),
                Expanded(
                  child: Text('Food details', style: AppTextStyles.screenTitle),
                ),
                if (food != null && food.isCustom)
                  IconButton(
                    tooltip: 'Edit custom food',
                    icon: const Icon(Icons.edit_outlined),
                    color: AppColors.textPrimary,
                    onPressed: () => context.go(AppRoutes.editCustomFood(food.id)),
                  ),
                if (food != null)
                  IconButton(
                    tooltip: isFav ? 'Remove from favorites' : 'Add to favorites',
                    icon: Icon(
                      isFav
                          ? Icons.favorite_rounded
                          : Icons.favorite_border_rounded,
                    ),
                    color: isFav ? AppColors.accent : AppColors.textPrimary,
                    onPressed: () => _toggleFavorite(food),
                  ),
              ],
            ),
          ),
          Expanded(
            child: _loading && food == null
                ? const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  )
                : food == null
                    ? const Center(
                        child: EmptyState(
                          icon: Icons.no_food_outlined,
                          title: 'Food not found',
                          message: "This dish isn't in the food database.",
                        ),
                      )
                    : _DetailsBody(
                        food: food,
                        selectedServing: _selectedServing ??
                            food.effectiveServingOptions.first,
                        servings: _servings,
                        mealType: _mealType,
                        selectedDate: _selectedDate,
                        quickQuantities: _quickQuantities,
                        onServingTap: () => _pickServingOption(food),
                        onStepQuantity: _stepQuantity,
                        onSelectQuantity: (q) => setState(() => _servings = q),
                        onSelectMealType: (m) => setState(() => _mealType = m),
                        onPickDate: _pickDate,
                      ),
          ),
          if (food != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _saving ? 'Adding...' : 'Add to Daily Log',
                  icon: _saving ? null : Icons.add_rounded,
                  onPressed: _saving ? null : () => _addToLog(food),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DetailsBody extends StatelessWidget {
  const _DetailsBody({
    required this.food,
    required this.selectedServing,
    required this.servings,
    required this.mealType,
    required this.selectedDate,
    required this.quickQuantities,
    required this.onServingTap,
    required this.onStepQuantity,
    required this.onSelectQuantity,
    required this.onSelectMealType,
    required this.onPickDate,
  });

  final FoodItem food;
  final FoodServingOption selectedServing;
  final double servings;
  final MealType mealType;
  final DateTime selectedDate;
  final List<double> quickQuantities;
  final VoidCallback onServingTap;
  final ValueChanged<double> onStepQuantity;
  final ValueChanged<double> onSelectQuantity;
  final ValueChanged<MealType> onSelectMealType;
  final VoidCallback onPickDate;

  @override
  Widget build(BuildContext context) {
    final scale = food.scaleFactorFor(selectedServing, servings);
    String grams(num perServing) => '${Formatters.number(perServing * scale)} g';
    final hasMultipleServings = food.effectiveServingOptions.length > 1;
    final hasMicros = food.fiber > 0 || food.sugar > 0 || food.sodium > 0;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 12),
      children: [
        AspectRatio(
          aspectRatio: 16 / 10,
          child: FoodImage(path: food.imagePath, borderRadius: 18),
        ),
        const SizedBox(height: 16),
        Text(food.category.toUpperCase(), style: AppTextStyles.overline),
        const SizedBox(height: 6),
        Text(food.name, style: AppTextStyles.pageTitle),
        if (food.description.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(food.description, style: AppTextStyles.subtitle),
        ],
        const SizedBox(height: 16),
        MacroSummaryRow(
          items: [
            MacroSummaryItem(
              value: Formatters.number(food.calories * scale),
              label: 'kcal',
              highlight: true,
            ),
            MacroSummaryItem(value: grams(food.protein), label: 'Protein'),
            MacroSummaryItem(value: grams(food.carbs), label: 'Carbs'),
            MacroSummaryItem(value: grams(food.fat), label: 'Fats'),
          ],
        ),
        if (hasMicros) ...[
          const SizedBox(height: 8),
          Text(
            'Fiber ${Formatters.decimal(food.fiber * scale)} g · '
            'Sugar ${Formatters.decimal(food.sugar * scale)} g · '
            'Sodium ${Formatters.number(food.sodium * scale)} mg',
            style: AppTextStyles.caption,
          ),
        ],
        if (food.ingredients.isNotEmpty) ...[
          const SizedBox(height: 18),
          Text('Ingredients', style: AppTextStyles.sectionTitle),
          const SizedBox(height: 6),
          Text(food.ingredients, style: AppTextStyles.subtitle),
        ],
        const SizedBox(height: 16),

        // Serving size selector
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          onTap: hasMultipleServings ? onServingTap : null,
          child: Row(
            children: [
              Expanded(
                child: Text('Serving size', style: AppTextStyles.subtitle),
              ),
              Text(
                selectedServing.displayLabel,
                style: AppTextStyles.caption.copyWith(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (hasMultipleServings) ...[
                const SizedBox(width: 4),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.textMuted,
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 10),

        // Quantity stepper (0.25 steps + quick presets)
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text('Servings', style: AppTextStyles.subtitle),
                  ),
                  IconButton(
                    tooltip: 'Decrease servings',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        servings > 0.25 ? () => onStepQuantity(-0.25) : null,
                    icon: const Icon(Icons.remove_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                  SizedBox(
                    width: 52,
                    child: Text(
                      Formatters.decimal(servings, maxDigits: 2),
                      textAlign: TextAlign.center,
                      style: AppTextStyles.sectionTitle,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Increase servings',
                    visualDensity: VisualDensity.compact,
                    onPressed:
                        servings < 100 ? () => onStepQuantity(0.25) : null,
                    icon: const Icon(Icons.add_circle_outline_rounded),
                    color: AppColors.primary,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              FilterChipRow<double>(
                options: quickQuantities,
                selected: servings,
                labelBuilder: (q) => '${Formatters.decimal(q)}×',
                onSelected: onSelectQuantity,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Meal category selector
        Text('Meal category', style: AppTextStyles.sectionTitle),
        const SizedBox(height: 8),
        FilterChipRow<MealType>(
          options: MealType.values,
          selected: mealType,
          labelBuilder: (m) => m.label,
          onSelected: onSelectMealType,
        ),
        const SizedBox(height: 12),

        // Date selector
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          onTap: onPickDate,
          child: Row(
            children: [
              const Icon(
                Icons.calendar_today_outlined,
                size: 18,
                color: AppColors.accent,
              ),
              const SizedBox(width: 10),
              Expanded(child: Text('Log date', style: AppTextStyles.subtitle)),
              Text(
                Formatters.diaryDate(selectedDate, DateTime.now()),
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
      ],
    );
  }
}
