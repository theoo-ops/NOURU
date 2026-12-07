import 'package:flutter/material.dart';

import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../models/food_item.dart';
import 'app_card.dart';
import 'food_image.dart';

/// Food database row with a "+" button that adds the dish to today.
class FoodListTile extends StatelessWidget {
  const FoodListTile({
    super.key,
    required this.food,
    this.onTap,
    this.onAdd,
    this.onEdit,
  });

  final FoodItem food;
  final VoidCallback? onTap;
  final VoidCallback? onAdd;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.fromLTRB(12, 12, 4, 12),
      onTap: onTap,
      child: Row(
        children: [
          FoodImage(path: food.imagePath, size: 52),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  food.name,
                  style: AppTextStyles.cardTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 2),
                Text(food.servingDetail, style: AppTextStyles.caption),
                const SizedBox(height: 4),
                Text(
                  '${Formatters.number(food.calories)} kcal',
                  style: AppTextStyles.kcal,
                ),
              ],
            ),
          ),
          if (onEdit != null)
            IconButton(
              tooltip: 'Edit ${food.name}',
              onPressed: onEdit,
              icon: const Icon(Icons.edit_outlined, size: 20),
              color: AppColors.textSecondary,
            ),
          IconButton(
            tooltip: 'Add ${food.name} to log',
            onPressed: onAdd,
            icon: const Icon(Icons.add_rounded),
            color: AppColors.accent,
          ),
        ],
      ),
    );
  }
}
