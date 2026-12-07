import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/meal_entry.dart';
import 'app_card.dart';
import 'food_image.dart';

/// Meal diary row (Food log): type label, time, name, serving and kcal.
class MealListTile extends StatelessWidget {
  const MealListTile({super.key, required this.entry, this.onTap});

  final MealEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          FoodImage(path: entry.food.imagePath, size: 56),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        entry.type.label.toUpperCase(),
                        style: AppTextStyles.overline,
                      ),
                    ),
                    Text(
                      Formatters.time(entry.loggedAt),
                      style: AppTextStyles.caption.copyWith(fontSize: 10),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  entry.food.name,
                  style: AppTextStyles.cardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(
                  '${entry.servingText} · ${Formatters.number(entry.calories)} kcal',
                  style: AppTextStyles.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}

/// Compact meal row on Today: meal type, food and serving, kcal in rose.
class MealSummaryTile extends StatelessWidget {
  const MealSummaryTile({super.key, required this.entry, this.onTap});

  final MealEntry entry;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(12),
      onTap: onTap,
      child: Row(
        children: [
          FoodImage(path: entry.food.imagePath, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(entry.type.label, style: AppTextStyles.cardTitle),
                const SizedBox(height: 2),
                Text(
                  '${entry.food.name} · ${entry.servingText}',
                  style: AppTextStyles.caption,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 4),
                Text(
                  '${Formatters.number(entry.calories)} kcal',
                  style: AppTextStyles.kcal,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
        ],
      ),
    );
  }
}
