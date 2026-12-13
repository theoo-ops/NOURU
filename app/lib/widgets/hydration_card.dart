import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';

/// "Stay hydrated" card with tappable glass squares and a + button.
class HydrationCard extends StatelessWidget {
  const HydrationCard({
    super.key,
    required this.filledGlasses,
    required this.totalGlasses,
    required this.intakeLabel,
    required this.onGlassTap,
    required this.onAdd,
  });

  final int filledGlasses;
  final int totalGlasses;

  /// e.g. "1.5 / 2 L"
  final String intakeLabel;
  final ValueChanged<int> onGlassTap;
  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 8, 10),
      decoration: BoxDecoration(
        color: AppColors.hydrationBg,
        borderRadius: BorderRadius.circular(AppRadius.card),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: Row(
              children: [
                const Icon(
                  Icons.water_drop_outlined,
                  size: 18,
                  color: AppColors.fats,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text('Stay hydrated', style: AppTextStyles.cardTitle),
                ),
                Text(
                  intakeLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.textPrimary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var i = 0; i < totalGlasses; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: _Glass(
                      index: i,
                      filled: i < filledGlasses,
                      onTap: () => onGlassTap(i),
                    ),
                  ),
                ),
              IconButton(
                tooltip: 'Add a glass of water',
                onPressed: onAdd,
                icon: const Icon(Icons.add_rounded),
                color: AppColors.textSecondary,
                iconSize: 20,
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Glass extends StatelessWidget {
  const _Glass({
    required this.index,
    required this.filled,
    required this.onTap,
  });

  final int index;
  final bool filled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: filled,
      label: 'Glass ${index + 1}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: AspectRatio(
          aspectRatio: 1.1,
          child: AnimatedContainer(
            duration: AppDurations.fast,
            decoration: BoxDecoration(
              color: filled ? AppColors.hydrationFilled : AppColors.hydrationEmpty,
              borderRadius: BorderRadius.circular(6),
            ),
          ),
        ),
      ),
    );
  }
}
