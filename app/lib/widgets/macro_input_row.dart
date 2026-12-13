import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import 'macro_progress_bar.dart';

/// Editable macro goal (Nutritional goals screen): name, gram field,
/// "72 g eaten", "22% of energy", progress bar and an inline error.
class MacroInputRow extends StatelessWidget {
  const MacroInputRow({
    super.key,
    required this.label,
    required this.color,
    required this.controller,
    required this.onChanged,
    required this.eatenGrams,
    required this.energyPercent,
    required this.progress,
    this.errorText,
  });

  final String label;
  final Color color;
  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final double eatenGrams;
  final int energyPercent;
  final double progress;
  final String? errorText;

  @override
  Widget build(BuildContext context) {
    final hasError = errorText != null;
    OutlineInputBorder border(Color c, [double width = 1]) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c, width: width),
        );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(label, style: AppTextStyles.cardTitle)),
            SizedBox(
              width: 84,
              child: Semantics(
                label: '$label goal in grams',
                textField: true,
                child: TextField(
                  controller: controller,
                  onChanged: onChanged,
                  keyboardType: TextInputType.number,
                  textInputAction: TextInputAction.done,
                  inputFormatters: [
                    FilteringTextInputFormatter.digitsOnly,
                    LengthLimitingTextInputFormatter(4),
                  ],
                  textAlign: TextAlign.end,
                  style: AppTextStyles.body.copyWith(fontWeight: FontWeight.w600),
                  decoration: InputDecoration(
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surface,
                    suffixText: ' g',
                    suffixStyle: AppTextStyles.caption,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    enabledBorder: border(hasError ? AppColors.error : AppColors.divider),
                    focusedBorder: border(
                      hasError ? AppColors.error : AppColors.accent,
                      1.4,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: Text(
                '${Formatters.number(eatenGrams)} g eaten',
                style: AppTextStyles.caption,
              ),
            ),
            Expanded(
              child: Text(
                '$energyPercent% of energy',
                style: AppTextStyles.caption,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        ProgressTrack(progress: progress, color: color),
        if (hasError) ...[
          const SizedBox(height: 6),
          Text(
            errorText!,
            style: AppTextStyles.caption.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}
