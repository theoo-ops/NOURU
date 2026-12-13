import 'package:flutter/material.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../providers/profile_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/feedback.dart';
import '../widgets/segmented_toggle.dart';

/// Settings & preferences: units, meal reminders, and account timezone.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  bool _saving = false;

  static String _mealLabel(backend.MealType meal) => switch (meal) {
        backend.MealType.breakfast => 'Breakfast',
        backend.MealType.lunch => 'Lunch',
        backend.MealType.dinner => 'Dinner',
        backend.MealType.snack => 'Snack',
      };

  static TimeOfDay _parseTime(String hhmm) {
    final parts = hhmm.split(':');
    final h = int.tryParse(parts.first) ?? 8;
    final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return TimeOfDay(hour: h.clamp(0, 23), minute: m.clamp(0, 59));
  }

  static String _formatSlot(String hhmm) {
    final tod = _parseTime(hhmm);
    return Formatters.time(DateTime(2026, 1, 1, tod.hour, tod.minute));
  }

  Future<void> _updateUnits(backend.Units units) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context.read<ProfileProvider>().updateProfile(units: units);
      if (!mounted) return;
      showAppSnackBar(
        context,
        units == backend.Units.metric
            ? 'Switched to Metric units'
            : 'Switched to Imperial units',
      );
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Could not update units: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _saveReminders(backend.ReminderSettings next) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await context
          .read<ProfileProvider>()
          .updateProfile(reminderSettings: next);
      if (mounted) showAppSnackBar(context, 'Reminder preferences saved');
    } catch (e) {
      if (mounted) showAppSnackBar(context, 'Could not save reminders: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickMealTime(
    backend.ReminderSettings current,
    backend.MealType meal,
  ) async {
    final slot =
        current.meals[meal] ?? backend.ReminderSettings.defaults.meals[meal]!;
    final picked = await showTimePicker(
      context: context,
      initialTime: _parseTime(slot.time),
    );
    if (picked == null || !mounted) return;
    final hh = picked.hour.toString().padLeft(2, '0');
    final mm = picked.minute.toString().padLeft(2, '0');
    final updatedMeals = Map<backend.MealType, backend.ReminderSlot>.from(
      current.meals,
    )..[meal] = backend.ReminderSlot(enabled: slot.enabled, time: '$hh:$mm');

    await _saveReminders(
      backend.ReminderSettings(enabled: current.enabled, meals: updatedMeals),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileProvider>().profile;
    final units = profile?.units ?? backend.Units.metric;
    final reminders =
        profile?.reminderSettings ?? backend.ReminderSettings.defaults;
    final timezone = profile?.timezone ?? 'Asia/Manila';

    return ShellPage(
      child: ListView(
        padding: const EdgeInsets.fromLTRB(12, 8, 20, 24),
        children: [
          Row(
            children: [
              const AppBackButton(fallbackLocation: AppRoutes.profile),
              Expanded(
                child: Text(
                  'Settings & preferences',
                  style: AppTextStyles.screenTitle,
                ),
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Units and meal logging reminders saved to your profile.',
                  style: AppTextStyles.subtitle,
                ),
                const SizedBox(height: 16),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Measurement units', style: AppTextStyles.cardTitle),
                      const SizedBox(height: 10),
                      SegmentedToggle<backend.Units>(
                        options: backend.Units.values,
                        selected: units,
                        labelBuilder: (u) => u == backend.Units.metric
                            ? 'Metric (kg, cm)'
                            : 'Imperial (lb, ft)',
                        onChanged: (u) {
                          if (u != units) _updateUnits(u);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          'Meal reminders',
                          style: AppTextStyles.cardTitle,
                        ),
                        subtitle: Text(
                          'Schedule local reminders on mobile devices',
                          style: AppTextStyles.caption,
                        ),
                        value: reminders.enabled,
                        onChanged: _saving
                            ? null
                            : (enabled) => _saveReminders(
                                  backend.ReminderSettings(
                                    enabled: enabled,
                                    meals: reminders.meals,
                                  ),
                                ),
                      ),
                      const Divider(),
                      for (final meal in backend.MealType.values) ...[
                        _MealReminderRow(
                          label: _mealLabel(meal),
                          enabled: reminders.enabled &&
                              (reminders.meals[meal]?.enabled ?? false),
                          timeLabel: _formatSlot(
                            reminders.meals[meal]?.time ??
                                backend.ReminderSettings.defaults.meals[meal]!
                                    .time,
                          ),
                          masterEnabled: reminders.enabled && !_saving,
                          onToggle: (val) {
                            final slot = reminders.meals[meal] ??
                                backend.ReminderSettings.defaults.meals[meal]!;
                            final updatedMeals =
                                Map<backend.MealType, backend.ReminderSlot>.from(
                              reminders.meals,
                            )..[meal] = backend.ReminderSlot(
                                    enabled: val,
                                    time: slot.time,
                                  );
                            _saveReminders(
                              backend.ReminderSettings(
                                enabled: reminders.enabled,
                                meals: updatedMeals,
                              ),
                            );
                          },
                          onPickTime: () => _pickMealTime(reminders, meal),
                        ),
                        if (meal != backend.MealType.snack) const Divider(),
                      ],
                      const SizedBox(height: 6),
                      Text(
                        'On Android and iOS, local notifications schedule up to 7 days ahead and cancel for today once that meal is logged.',
                        style: AppTextStyles.caption,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                AppCard(
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        color: AppColors.primary,
                        size: 20,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text('Timezone', style: AppTextStyles.cardTitle),
                      ),
                      Text(timezone, style: AppTextStyles.subtitle),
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

class _MealReminderRow extends StatelessWidget {
  const _MealReminderRow({
    required this.label,
    required this.enabled,
    required this.timeLabel,
    required this.masterEnabled,
    required this.onToggle,
    required this.onPickTime,
  });

  final String label;
  final bool enabled;
  final String timeLabel;
  final bool masterEnabled;
  final ValueChanged<bool> onToggle;
  final VoidCallback onPickTime;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.body.copyWith(
                color: masterEnabled
                    ? AppColors.textPrimary
                    : AppColors.textSecondary,
              ),
            ),
          ),
          InkWell(
            onTap: masterEnabled ? onPickTime : null,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.blush,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                timeLabel,
                style: AppTextStyles.caption.copyWith(
                  color: AppColors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          Switch(
            value: enabled,
            onChanged: masterEnabled ? onToggle : null,
          ),
        ],
      ),
    );
  }
}
