import 'package:flutter/material.dart';

import '../core/constants.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/feedback.dart';

/// Help & support: documentation grounded in the NOURU repository.
class HelpScreen extends StatelessWidget {
  const HelpScreen({super.key});

  static const List<({String question, String answer})> _faqs = [
    (
      question: 'How are daily totals calculated?',
      answer:
          'Daily totals sum the calories (kcal), macronutrients (grams), and sodium (mg) from your logged meals for each calendar day. You can customize your daily calorie and macro targets anytime in Nutritional goals.',
    ),
    (
      question: 'Where does the nutrition data come from?',
      answer:
          'Nutrition values come from the Pinoy Food Database (Filipino dishes with per-serving estimates) and USDA FoodData Central.',
    ),
    (
      question: 'How does hydration tracking work?',
      answer:
          'Each water glass counts as 250 ml toward the default 8-glass (2 L) daily target. Tap any glass on Today to fill up to it, or tap the last filled glass to undo one glass.',
    ),
    (
      question: 'How do meal reminders work?',
      answer:
          'You can toggle Breakfast, Lunch, Dinner, and Snack reminders and set their times in Settings & preferences. On Android and iOS, local on-device notifications schedule up to 7 days ahead and cancel today’s reminder once that meal is logged.',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 20, 24),
        children: [
          Row(
            children: [
              const AppBackButton(fallbackLocation: AppRoutes.profile),
              Expanded(
                child: Text('Help & support', style: AppTextStyles.screenTitle),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'How NOURU tracks your meals, hydration, and goals.',
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: 16),
                AppCard(
                  color: AppColors.blush,
                  shadow: false,
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
                        decoration: const BoxDecoration(
                          color: AppColors.primary,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.rice_bowl_outlined,
                          color: Colors.white,
                          size: 22,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${AppStrings.appName} – ${AppStrings.fullName}',
                              style: AppTextStyles.cardTitle,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Version 0.1.0 · Fuel Your Day, The Healthy Way!',
                              style: AppTextStyles.caption,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  child: Column(
                    children: [
                      for (var i = 0; i < _faqs.length; i++) ...[
                        ExpansionTile(
                          tilePadding: const EdgeInsets.symmetric(horizontal: 6),
                          childrenPadding:
                              const EdgeInsets.fromLTRB(6, 0, 6, 14),
                          shape: const Border(),
                          collapsedShape: const Border(),
                          iconColor: AppColors.primary,
                          collapsedIconColor: AppColors.textSecondary,
                          title: Text(
                            _faqs[i].question,
                            style: AppTextStyles.cardTitle,
                          ),
                          children: [
                            Text(
                              _faqs[i].answer,
                              style: AppTextStyles.body.copyWith(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                        if (i < _faqs.length - 1) const Divider(),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
