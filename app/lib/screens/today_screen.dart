
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/nutrition_goal.dart';
import '../providers/daily_log_provider.dart';
import '../providers/food_filter_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/hydration_provider.dart';
import '../providers/profile_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/calorie_ring.dart';
import '../widgets/empty_state.dart';
import '../widgets/feedback.dart';
import '../widgets/hydration_card.dart';
import '../widgets/macro_progress_bar.dart';
import '../widgets/meal_list_tile.dart';
import '../widgets/section_header.dart';

/// Home: greeting, daily calorie balance, hydration and today's meals.
class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();

    final profile = context.watch<ProfileProvider>().profile;
    final userName = profile?.displayName.trim() ?? '';

    final firstName = userName.isEmpty
        ? ''
        : userName.split(RegExp(r'\s+')).first;

    final log = context.watch<DailyLogProvider>();
    final goal = context.watch<GoalsProvider>().goal;
    final hydration = context.watch<HydrationProvider>();

    final meals = log.entriesOn(now);

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          _Header(
            now: now,
            firstName: firstName,
          ),

          const SizedBox(height: 18),

          _DailyBalanceCard(
            totals: log.todayTotals,
            goal: goal,
          ),

          const SizedBox(height: 14),

          HydrationCard(
            filledGlasses: hydration.filledGlasses,
            totalGlasses: hydration.totalGlasses,
            intakeLabel:
                '${Formatters.decimal(hydration.litres)} / ${Formatters.decimal(hydration.goalLitres)} L',
            onGlassTap: hydration.tapGlass,
            onAdd: () {
              if (!hydration.addGlass()) {
                showAppSnackBar(
                  context,
                  "You've reached today's water goal. Nice!",
                );
              }
            },
          ),

          const SizedBox(height: 22),

          SectionHeader(
            title: "Today's meals",
            actionLabel: 'View all',
            onAction: () {
              context.read<FoodFilterProvider>().showToday();
              context.go(AppRoutes.foodLog);
            },
          ),

          const SizedBox(height: 8),

          if (meals.isEmpty)
            const EmptyState(
              icon: Icons.restaurant_menu_rounded,
              title: 'No meals yet today',
              message: 'Log your first meal from the Food log tab.',
            )
          else
            for (final meal in meals)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: MealSummaryTile(
                  entry: meal,
                  onTap: () => context.go(
                    AppRoutes.foodDetails(
                      meal.foodRefId ?? meal.food.id,
                      source: meal.effectiveSource,
                    ),
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.now,
    required this.firstName,
  });

  final DateTime now;
  final String firstName;

  @override
  Widget build(BuildContext context) {
    final greeting = Formatters.greeting(now).replaceAll('!', '');

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                Formatters.longDate(now).toUpperCase(),
                style: AppTextStyles.overline.copyWith(
                  fontSize: 10.5,
                ),
              ),

              const SizedBox(height: 4),

              Text(
                firstName.isEmpty
                    ? '$greeting!'
                    : '$greeting, $firstName!',
                style: AppTextStyles.greeting,
              ),
            ],
          ),
        ),

        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.surface,
            shape: BoxShape.circle,
            boxShadow: AppShadows.card,
          ),
          child: IconButton(
            tooltip: 'Notifications',
            icon: const Icon(
              Icons.notifications_none_rounded,
              size: 20,
            ),
            color: AppColors.primary,
            onPressed: () {
              showAppSnackBar(
                context,
                "You're all caught up. No new notifications.",
              );
            },
          ),
        ),
      ],
    );
  }
}

class _DailyBalanceCard extends StatelessWidget {
  const _DailyBalanceCard({
    required this.totals,
    required this.goal,
  });

  final NutritionTotals totals;
  final NutritionGoal goal;

  @override
  Widget build(BuildContext context) {
    final remaining = goal.isUnset
        ? 0.0
        : goal.calories - totals.calories;

    final isOver = !goal.isUnset && remaining < 0;

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Your daily balance',
                  style: AppTextStyles.cardTitle,
                ),
              ),
              Text(
                '${Formatters.number(goal.calories)} kcal goal',
                style: AppTextStyles.caption,
              ),
            ],
          ),

          const SizedBox(height: 14),

          LayoutBuilder(
            builder: (context, constraints) {
              final ringSize = (constraints.maxWidth * 0.36)
                  .clamp(96.0, 132.0)
                  .toDouble();

              return Row(
                children: [
                  CalorieRing(
                    eaten: totals.calories,
                    goal: goal.calories,
                    size: ringSize,
                  ),

                  const SizedBox(width: 18),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(
                            Formatters.number(remaining.abs()),
                            style: AppTextStyles.bigNumber.copyWith(
                              fontSize: 30,
                            ),
                          ),
                        ),

                        Text(
                          isOver ? 'kcal over' : 'kcal remaining',
                          style: AppTextStyles.subtitle,
                        ),

                        const SizedBox(height: 6),

                        Text(
                          goal.isUnset
                              ? 'Set your daily goal in Profile.'
                              : (isOver
                                  ? "You've passed today's goal."
                                  : "You're nourishing your day."),
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),

          const SizedBox(height: 16),

          Row(
            children: [
              Expanded(
                child: MacroProgressBar(
                  label: 'Protein',
                  current: totals.protein,
                  goal: goal.protein,
                  color: AppColors.protein,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: MacroProgressBar(
                  label: 'Carbs',
                  current: totals.carbs,
                  goal: goal.carbs,
                  color: AppColors.carbs,
                ),
              ),

              const SizedBox(width: 12),

              Expanded(
                child: MacroProgressBar(
                  label: 'Fats',
                  current: totals.fat,
                  goal: goal.fat,
                  color: AppColors.fats,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
