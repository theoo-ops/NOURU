import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../data/mock_data.dart';
import '../models/food_item.dart';
import '../providers/daily_log_provider.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/buttons.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/food_image.dart';
import '../widgets/macro_summary_row.dart';

/// Food details: photo, macros, ingredients, serving size and
/// "Add to Daily Log".
class FoodDetailsScreen extends StatefulWidget {
  const FoodDetailsScreen({
    super.key,
    required this.foodId,
    required this.backLocation,
  });

  final String foodId;

  /// Where the back button goes if there is no screen to pop to.
  final String backLocation;

  @override
  State<FoodDetailsScreen> createState() => _FoodDetailsScreenState();
}

class _FoodDetailsScreenState extends State<FoodDetailsScreen> {
  static const List<double> _servingOptions = [0.5, 1, 1.5, 2];

  bool _isFavorite = false;
  double _servings = 1;

  Future<void> _pickServings(FoodItem food) async {
    final picked = await showModalBottomSheet<double>(
      context: context,
      useRootNavigator: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Serving size', style: AppTextStyles.sectionTitle),
            const SizedBox(height: 8),
            for (final option in _servingOptions)
              ListTile(
                title: Text(
                  option == 1
                      ? food.servingSize
                      : '${Formatters.decimal(option)} × ${food.servingSize}',
                  style: AppTextStyles.body,
                ),
                trailing: option == _servings
                    ? const Icon(Icons.check_rounded, color: AppColors.accent)
                    : null,
                onTap: () => Navigator.of(sheetContext).pop(option),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => _servings = picked);
  }

  void _addToLog(FoodItem food) {
    final entry = context.read<DailyLogProvider>().addFood(food, servings: _servings);
    showAppSnackBar(
      context,
      'Added ${food.name} to ${entry.type.label.toLowerCase()} · ${Formatters.number(entry.calories)} kcal',
    );
  }

  @override
  Widget build(BuildContext context) {
    final food = MockData.foodById(widget.foodId);

    return ShellPage(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(
              children: [
                AppBackButton(fallbackLocation: widget.backLocation),
                Expanded(child: Text('Food details', style: AppTextStyles.screenTitle)),
                if (food != null)
                  IconButton(
                    tooltip: _isFavorite ? 'Remove from favorites' : 'Add to favorites',
                    icon: Icon(
                      _isFavorite ? Icons.favorite_rounded : Icons.favorite_border_rounded,
                    ),
                    color: _isFavorite ? AppColors.accent : AppColors.textPrimary,
                    onPressed: () => setState(() => _isFavorite = !_isFavorite),
                  ),
              ],
            ),
          ),
          Expanded(
            child: food == null
                ? const Center(
                    child: EmptyState(
                      icon: Icons.no_food_outlined,
                      title: 'Food not found',
                      message: "This dish isn't in the food database.",
                    ),
                  )
                : _Details(
                    food: food,
                    servings: _servings,
                    onServingTap: () => _pickServings(food),
                  ),
          ),
          if (food != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: 'Add to Daily Log',
                  icon: Icons.add_rounded,
                  onPressed: () => _addToLog(food),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Details extends StatelessWidget {
  const _Details({
    required this.food,
    required this.servings,
    required this.onServingTap,
  });

  final FoodItem food;
  final double servings;
  final VoidCallback onServingTap;

  @override
  Widget build(BuildContext context) {
    String grams(int perServing) => '${Formatters.number(perServing * servings)} g';

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 8),
      children: [
        AspectRatio(
          aspectRatio: 16 / 11,
          child: FoodImage(path: food.imagePath, borderRadius: 18),
        ),
        const SizedBox(height: 16),
        Text(food.category.toUpperCase(), style: AppTextStyles.overline),
        const SizedBox(height: 6),
        Text(food.name, style: AppTextStyles.pageTitle),
        const SizedBox(height: 4),
        Text(food.description, style: AppTextStyles.subtitle),
        const SizedBox(height: 16),
        MacroSummaryRow(
          items: [
            MacroSummaryItem(
              value: Formatters.number(food.calories * servings),
              label: 'kcal',
              highlight: true,
            ),
            MacroSummaryItem(value: grams(food.protein), label: 'Protein'),
            MacroSummaryItem(value: grams(food.carbs), label: 'Carbs'),
            MacroSummaryItem(value: grams(food.fat), label: 'Fats'),
          ],
        ),
        const SizedBox(height: 20),
        Text('Ingredients', style: AppTextStyles.sectionTitle),
        const SizedBox(height: 6),
        Text(food.ingredients, style: AppTextStyles.subtitle),
        const SizedBox(height: 16),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          onTap: onServingTap,
          child: Row(
            children: [
              Expanded(child: Text('Serving size', style: AppTextStyles.subtitle)),
              Text(
                servings == 1
                    ? food.servingSize
                    : '${Formatters.decimal(servings)} × ${food.servingSize}',
                style: AppTextStyles.caption.copyWith(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
            ],
          ),
        ),
      ],
    );
  }
}
