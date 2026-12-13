import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'app_card.dart';

class MacroSummaryItem {
  const MacroSummaryItem({
    required this.value,
    required this.label,
    this.highlight = false,
  });

  final String value;
  final String label;

  /// Shown in rose instead of dark text (the kcal column).
  final bool highlight;
}

/// Card with equal columns split by thin dividers (520 kcal | 32 g ...).
class MacroSummaryRow extends StatelessWidget {
  const MacroSummaryRow({super.key, required this.items});

  final List<MacroSummaryItem> items;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 4),
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < items.length; i++) ...[
              if (i > 0)
                const VerticalDivider(
                  width: 1,
                  thickness: 1,
                  indent: 4,
                  endIndent: 4,
                  color: AppColors.divider,
                ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        items[i].value,
                        style: AppTextStyles.bigNumber.copyWith(
                          fontSize: 20,
                          color: items[i].highlight
                              ? AppColors.accent
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(items[i].label, style: AppTextStyles.caption),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
