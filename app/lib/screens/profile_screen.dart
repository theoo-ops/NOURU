import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/auth_provider.dart';
import '../providers/daily_log_provider.dart';
import '../providers/goals_provider.dart';
import '../providers/profile_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/profile_menu_tile.dart';
import '../widgets/section_header.dart';
import '../widgets/stat_card.dart';

/// My profile: avatar, stats, goal card and settings menu.
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final profile = context.watch<ProfileProvider>().profile;
    final log = context.watch<DailyLogProvider>();
    final goal = context.watch<GoalsProvider>().goal;

    final profileName = profile?.displayName.trim() ?? '';
    final authName = auth.displayName?.trim() ?? '';
    final displayName = profileName.isNotEmpty
        ? profileName
        : (authName.isNotEmpty ? authName : 'NOURU Member');
    final email = (profile?.email?.trim().isNotEmpty ?? false)
        ? profile!.email!.trim()
        : (auth.email?.trim() ?? '');
    final photoUrl = auth.photoUrl;
    final currentWeight = profile?.currentWeightKg != null
        ? Formatters.decimal(profile!.currentWeightKg!)
        : '—';

    return ShellPage(
      child: ListView(
        padding: AppSpacing.page,
        children: [
          PageHeader(
            title: 'My profile',
            trailing: TextButton(
              onPressed: () => context.go(AppRoutes.editProfile),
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
              label: photoUrl != null ? 'Profile photo' : 'Profile photo placeholder',
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 88,
                  height: 88,
                  color: const Color(0xFFD9D9D9),
                  child: photoUrl == null
                      ? null
                      : Image.network(
                          photoUrl,
                          width: 88,
                          height: 88,
                          fit: BoxFit.cover,
                          errorBuilder: (context, error, stackTrace) =>
                              const SizedBox.shrink(),
                        ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          Text(
            displayName,
            textAlign: TextAlign.center,
            style: AppTextStyles.sectionTitle.copyWith(fontSize: 18),
          ),
          const SizedBox(height: 2),
          Text(
            email,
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
              StatCard(value: currentWeight, label: 'kg current'),
              StatCard(value: '${log.daysLogged}', label: 'days logged'),
              StatCard(value: '${log.dayStreak}', label: 'day streak'),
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
                      Text(
                        goal.isUnset
                            ? 'Set your nutritional goals'
                            : 'Daily nutrition target',
                        style: AppTextStyles.cardTitle,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        goal.isUnset
                            ? '0 kcal · Tap to customize your daily targets'
                            : '${Formatters.number(goal.calories)} kcal · ${goal.protein}g P · ${goal.carbs}g C · ${goal.fat}g F',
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
                  onTap: () => context.go(AppRoutes.settings),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.help_outline_rounded,
                  label: 'Help & support',
                  onTap: () => context.go(AppRoutes.help),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.shield_outlined,
                  label: 'Privacy & security',
                  onTap: () => context.go(AppRoutes.privacy),
                ),
                const Divider(),
                ProfileMenuTile(
                  icon: Icons.logout_rounded,
                  label: 'Sign out',
                  onTap: () => context.read<AuthProvider>().signOut(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
