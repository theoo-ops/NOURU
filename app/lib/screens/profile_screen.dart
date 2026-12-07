import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../data/mock_data.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/feedback.dart';
import '../widgets/profile_menu_tile.dart';
import '../widgets/section_header.dart';
import '../widgets/stat_card.dart';

/// My profile: avatar, stats, goal card and settings menu.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    const profile = MockData.profile;

    void comingSoon(String title, IconData icon) => showPlaceholderSheet(
          context,
          title: title,
          message: 'This section is coming soon in the NOURU prototype.',
          icon: icon,
        );

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          PageHeader(
            title: 'My profile',
            trailing: TextButton(
              onPressed: () => comingSoon('Edit profile', Icons.edit_outlined),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.accent,
                minimumSize: const Size(0, 32),
                padding: const EdgeInsets.symmetric(horizontal: 8),
              ),
              child: Text(
                'Edit',
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.accent,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Center(
            child: Semantics(
              label: 'Profile photo placeholder',
              child: Container(
                width: 88,
                height: 88,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9D9D9),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            profile.name,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            profile.email,
            textAlign: TextAlign.center,
            style: AppTextStyles.caption,
          ),
          const SizedBox(height: 10),
          Center(
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.blush,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                'NOURU MEMBER',
                style: AppTextStyles.overline.copyWith(fontSize: 9.5),
              ),
            ),
          ),
          const SizedBox(height: 20),
          StatRow(
            stats: [
              StatCard(
                value: Formatters.decimal(profile.currentWeightKg),
                label: 'kg current',
              ),
              StatCard(value: '${profile.daysLogged}', label: 'days logged'),
              StatCard(value: '${profile.dayStreak}', label: 'day streak'),
            ],
          ),
          const SizedBox(height: 14),
          // Goal card
          AppCard(
            color: AppColors.blush,
            shadow: false,
            onTap: () => context.go(AppRoutes.goals),
            child: Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: const BoxDecoration(
                    color: AppColors.surface,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.track_changes_rounded,
                    color: AppColors.accent,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(profile.goalTitle, style: AppTextStyles.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        'Goal: ${Formatters.decimal(profile.goalWeightKg)} kg · ${profile.goalNote}',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right_rounded, color: AppColors.primary),
              ],
            ),
          ),
          const SizedBox(height: 14),
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Column(
              children: [
                ProfileMenuTile(
                  icon: Icons.track_changes_rounded,
                  label: 'Nutritional goals',
                  onTap: () => context.go(AppRoutes.goals),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.settings_outlined,
                  label: 'Settings & preferences',
                  onTap: () => comingSoon('Settings & preferences', Icons.settings_outlined),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.help_outline_rounded,
                  label: 'Help & support',
                  onTap: () => comingSoon('Help & support', Icons.help_outline_rounded),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.shield_outlined,
                  label: 'Privacy & security',
                  onTap: () => comingSoon('Privacy & security', Icons.shield_outlined),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
