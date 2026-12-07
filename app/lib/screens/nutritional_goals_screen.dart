import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/validators.dart';
import '../models/nutrition_goal.dart';
import '../providers/daily_log_provider.dart';
import '../providers/goals_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/buttons.dart';
import '../widgets/feedback.dart';
import '../widgets/macro_input_row.dart';

/// Nutritional goals: calorie budget (−/+ 50) and editable macro grams.
/// Edits are a local draft; "Save Changes" writes them to GoalsProvider.
class NutritionalGoalsScreen extends StatefulWidget {
  const NutritionalGoalsScreen({super.key});

  @override
  State<NutritionalGoalsScreen> createState() => _NutritionalGoalsScreenState();
}

class _NutritionalGoalsScreenState extends State<NutritionalGoalsScreen> {
  late int _calories;
  late final TextEditingController _protein;
  late final TextEditingController _carbs;
  late final TextEditingController _fat;

  @override
  void initState() {
    super.initState();
    // Start the draft from the saved goals.
    final saved = context.read<GoalsProvider>().goal;
    _calories = saved.isUnset ? 0 : saved.calories;
    _protein = TextEditingController(text: saved.isUnset ? '' : '${saved.protein}');
    _carbs = TextEditingController(text: saved.isUnset ? '' : '${saved.carbs}');
    _fat = TextEditingController(text: saved.isUnset ? '' : '${saved.fat}');
  }

  @override
  void dispose() {
    _protein.dispose();
    _carbs.dispose();
    _fat.dispose();
    super.dispose();
  }

  String? get _proteinError => Validators.intInRange(
        _protein.text,
        min: GoalLimits.proteinMin,
        max: GoalLimits.proteinMax,
        label: 'Protein',
      );

  String? get _carbsError => Validators.intInRange(
        _carbs.text,
        min: GoalLimits.carbsMin,
        max: GoalLimits.carbsMax,
        label: 'Carbohydrates',
      );

  String? get _fatError => Validators.intInRange(
        _fat.text,
        min: GoalLimits.fatMin,
        max: GoalLimits.fatMax,
        label: 'Fats',
      );

  bool get _caloriesValid =>
      _calories >= GoalLimits.caloriesMin && _calories <= GoalLimits.caloriesMax;

  bool get _isValid =>
      _caloriesValid && _proteinError == null && _carbsError == null && _fatError == null;

  /// Parsed grams, or 0 while the field is empty/invalid.
  static int _grams(TextEditingController c) => int.tryParse(c.text.trim()) ?? 0;

  void _changeCalories(int delta) {
    setState(() {
      if (_calories == 0 && delta > 0) {
        _calories = GoalLimits.caloriesMin;
      } else {
        _calories = (_calories + delta).clamp(GoalLimits.caloriesMin, GoalLimits.caloriesMax);
      }
    });
  }

  void _save() {
    if (!_isValid) return;
    FocusScope.of(context).unfocus();
    context.read<GoalsProvider>().updateGoal(
          NutritionGoal(
            calories: _calories,
            protein: _grams(_protein),
            carbs: _grams(_carbs),
            fat: _grams(_fat),
          ),
        );
    showAppSnackBar(context, 'Nutritional goals saved');
    popOr(context, AppRoutes.profile);
  }

  @override
  Widget build(BuildContext context) {
    final eaten = context.watch<DailyLogProvider>().todayTotals;

    return ShellPage(
      child: GestureDetector(
        // Tap outside a field to close the keyboard.
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 16),
                children: [
                  Row(
                    children: [
                      const AppBackButton(fallbackLocation: AppRoutes.profile),
                      Expanded(
                        child: Text('Nutritional goals', style: AppTextStyles.screenTitle),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Build a plan that feels like you.',
                          style: AppTextStyles.subtitle,
                        ),
                        const SizedBox(height: 16),
                        _CalorieBudgetCard(
                          calories: _calories,
                          eaten: eaten.calories,
                          onDecrease: _calories > GoalLimits.caloriesMin
                              ? () => _changeCalories(-GoalLimits.caloriesStep)
                              : null,
                          onIncrease: _calories < GoalLimits.caloriesMax
                              ? () => _changeCalories(GoalLimits.caloriesStep)
                              : null,
                        ),
                        const SizedBox(height: 22),
                        Text('Daily macronutrients', style: AppTextStyles.sectionTitle),
                        const SizedBox(height: 2),
                        Text(
                          "Today's progress toward your goals",
                          style: AppTextStyles.caption,
                        ),
                        const SizedBox(height: 12),
                        AppCard(
                          child: Column(
                            children: [
                              _macroRow(
                                label: 'Protein',
                                color: AppColors.protein,
                                controller: _protein,
                                eaten: eaten.protein,
                                kcalPerGram: NutritionGoal.kcalPerGramProtein,
                                error: _protein.text.isEmpty ? null : _proteinError,
                              ),
                              const SizedBox(height: 20),
                              _macroRow(
                                label: 'Carbohydrates',
                                color: AppColors.carbs,
                                controller: _carbs,
                                eaten: eaten.carbs,
                                kcalPerGram: NutritionGoal.kcalPerGramCarbs,
                                error: _carbs.text.isEmpty ? null : _carbsError,
                              ),
                              const SizedBox(height: 20),
                              _macroRow(
                                label: 'Fats',
                                color: AppColors.fats,
                                controller: _fat,
                                eaten: eaten.fat,
                                kcalPerGram: NutritionGoal.kcalPerGramFat,
                                error: _fat.text.isEmpty ? null : _fatError,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 14),
                        const _QuoteChip(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: 'Save Changes',
                  onPressed: _isValid ? _save : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _macroRow({
    required String label,
    required Color color,
    required TextEditingController controller,
    required double eaten,
    required int kcalPerGram,
    required String? error,
  }) {
    final grams = _grams(controller);
    return MacroInputRow(
      label: label,
      color: color,
      controller: controller,
      onChanged: (_) => setState(() {}),
      eatenGrams: eaten,
      energyPercent: NutritionGoal.energyPercent(grams, kcalPerGram, _calories),
      progress: grams <= 0 ? 0.0 : eaten / grams,
      errorText: error,
    );
  }
}

/// Maroon card with the daily calorie budget and −/+ buttons.
class _CalorieBudgetCard extends StatelessWidget {
  const _CalorieBudgetCard({
    required this.calories,
    required this.eaten,
    required this.onDecrease,
    required this.onIncrease,
  });

  final int calories;
  final double eaten;
  final VoidCallback? onDecrease;
  final VoidCallback? onIncrease;

  @override
  Widget build(BuildContext context) {
    final remaining = (calories - eaten).clamp(0, double.infinity);
    final light = AppTextStyles.caption.copyWith(
      color: Colors.white.withValues(alpha: 0.75),
      fontSize: 12,
    );

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'DAILY CALORIE BUDGET',
            style: AppTextStyles.overline.copyWith(
              color: Colors.white.withValues(alpha: 0.75),
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Text.rich(
                    TextSpan(
                      children: [
                        TextSpan(
                          text: Formatters.number(calories),
                          style: AppTextStyles.bigNumber.copyWith(
                            fontSize: 34,
                            color: Colors.white,
                          ),
                        ),
                        TextSpan(text: '  kcal', style: light),
                      ],
                    ),
                  ),
                ),
              ),
              _RoundButton(
                icon: Icons.remove_rounded,
                tooltip: 'Decrease by ${GoalLimits.caloriesStep} kcal',
                onPressed: onDecrease,
              ),
              const SizedBox(width: 10),
              _RoundButton(
                icon: Icons.add_rounded,
                tooltip: 'Increase by ${GoalLimits.caloriesStep} kcal',
                onPressed: onIncrease,
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(child: Text('${Formatters.number(eaten)} eaten', style: light)),
              Text('${Formatters.number(remaining)} remaining', style: light),
            ],
          ),
        ],
      ),
    );
  }
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      icon: Icon(icon, size: 20),
      style: IconButton.styleFrom(
        backgroundColor: Colors.white.withValues(alpha: 0.18),
        foregroundColor: Colors.white,
        disabledBackgroundColor: Colors.white.withValues(alpha: 0.08),
        disabledForegroundColor: Colors.white.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        minimumSize: const Size(36, 36),
      ),
    );
  }
}

class _QuoteChip extends StatelessWidget {
  const _QuoteChip();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.blush,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          const Icon(Icons.spa_outlined, size: 15, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Balanced nutrition, one day at a time.',
              style: AppTextStyles.caption.copyWith(color: AppColors.textPrimary),
            ),
          ),
        ],
      ),
    );
  }
}
