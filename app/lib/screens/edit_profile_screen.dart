import 'package:flutter/material.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/validators.dart';
import '../providers/auth_provider.dart';
import '../providers/profile_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/buttons.dart';
import '../widgets/feedback.dart';
import '../widgets/segmented_toggle.dart';

/// Edit profile: personal details, body metrics, activity level, and goal type.
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  bool _initialized = false;
  bool _saving = false;

  String? _birthDate;
  backend.Sex? _sex;
  backend.ActivityLevel _activityLevel = backend.ActivityLevel.light;
  backend.GoalType _goalType = backend.GoalType.maintain;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    final profile = context.read<ProfileProvider>().profile;
    final auth = context.read<AuthProvider>();
    _nameController.text =
        profile?.displayName ?? auth.displayName ?? '';
    _birthDate = profile?.birthDate;
    _sex = profile?.sex;
    if (profile?.heightCm != null) {
      _heightController.text = Formatters.decimal(profile!.heightCm!);
    }
    if (profile?.currentWeightKg != null) {
      _weightController.text = Formatters.decimal(profile!.currentWeightKg!);
    }
    _activityLevel = profile?.activityLevel ?? backend.ActivityLevel.light;
    _goalType = profile?.goalType ?? backend.GoalType.maintain;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  bool get _busy => _saving;

  static String _activityLabel(backend.ActivityLevel level) => switch (level) {
        backend.ActivityLevel.sedentary => 'Sedentary (little or no exercise)',
        backend.ActivityLevel.light => 'Light (1–3 days/week)',
        backend.ActivityLevel.moderate => 'Moderate (3–5 days/week)',
        backend.ActivityLevel.active => 'Active (6–7 days/week)',
        backend.ActivityLevel.veryActive => 'Very active (intense daily)',
      };

  static String _goalLabel(backend.GoalType type) => switch (type) {
        backend.GoalType.lose => 'Lose',
        backend.GoalType.maintain => 'Maintain',
        backend.GoalType.gain => 'Gain',
      };

  Future<void> _pickBirthDate() async {
    final now = DateTime.now();
    final initial = DateTime.tryParse(_birthDate ?? '') ??
        DateTime(now.year - 25, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isAfter(now) ? now : initial,
      firstDate: DateTime(1920),
      lastDate: now,
    );
    if (picked == null || !mounted) return;
    final y = picked.year.toString().padLeft(4, '0');
    final m = picked.month.toString().padLeft(2, '0');
    final d = picked.day.toString().padLeft(2, '0');
    setState(() => _birthDate = '$y-$m-$d');
  }

  Future<bool> _persistForm() async {
    if (!(_formKey.currentState?.validate() ?? false)) return false;

    final profiles = context.read<ProfileProvider>();
    final auth = context.read<AuthProvider>();
    final existingWeight = profiles.profile?.currentWeightKg;

    final heightText = _heightController.text.trim();
    final height = heightText.isEmpty ? null : double.parse(heightText);

    final weightText = _weightController.text.trim();
    final weight = weightText.isEmpty ? null : double.parse(weightText);

    await profiles.updateProfile(
      displayName: _nameController.text.trim(),
      birthDate: _birthDate,
      clearBirthDate: _birthDate == null,
      sex: _sex,
      clearSex: _sex == null,
      heightCm: height,
      clearHeight: height == null,
      activityLevel: _activityLevel,
      goalType: _goalType,
    );

    if (weight != null && weight != existingWeight) {
      await profiles.logWeight(weight);
    }
    await auth.refreshUser();
    return true;
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    setState(() => _saving = true);
    try {
      final ok = await _persistForm();
      if (!mounted || !ok) return;
      showAppSnackBar(context, 'Profile updated');
      popOr(context, AppRoutes.profile);
    } catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, 'Could not save profile: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return ShellPage(
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        behavior: HitTestBehavior.translucent,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 8, 20, 16),
                children: [
                  Row(
                    children: [
                      const AppBackButton(fallbackLocation: AppRoutes.profile),
                      Expanded(
                        child: Text(
                          'Edit profile',
                          style: AppTextStyles.screenTitle,
                        ),
                      ),
                    ],
                  ),
                  Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            'Update your personal details and body metrics.',
                            style: AppTextStyles.subtitle,
                          ),
                          const SizedBox(height: 16),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                TextFormField(
                                  controller: _nameController,
                                  enabled: !_busy,
                                  textCapitalization: TextCapitalization.words,
                                  decoration: _decoration(
                                    label: 'Display name',
                                    hint: 'Your name',
                                  ),
                                  validator: Validators.displayName,
                                ),
                                const SizedBox(height: 14),
                                InkWell(
                                  onTap: _busy ? null : _pickBirthDate,
                                  borderRadius:
                                      BorderRadius.circular(AppRadius.md),
                                  child: InputDecorator(
                                    decoration: _decoration(
                                      label: 'Birth date',
                                      suffixIcon: _birthDate == null
                                          ? const Icon(
                                              Icons.calendar_today_outlined,
                                              size: 18,
                                              color: AppColors.textSecondary,
                                            )
                                          : IconButton(
                                              tooltip: 'Clear birth date',
                                              icon: const Icon(
                                                Icons.close_rounded,
                                                size: 18,
                                                color: AppColors.textSecondary,
                                              ),
                                              onPressed: _busy
                                                  ? null
                                                  : () => setState(
                                                        () => _birthDate = null,
                                                      ),
                                            ),
                                    ),
                                    child: Text(
                                      _birthDate ?? 'Select date (optional)',
                                      style: _birthDate == null
                                          ? AppTextStyles.caption.copyWith(
                                              color: AppColors.textMuted,
                                              fontSize: 13,
                                            )
                                          : AppTextStyles.body,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 14),
                                DropdownButtonFormField<backend.Sex?>(
                                  initialValue: _sex,
                                  decoration: _decoration(label: 'Sex'),
                                  items: const [
                                    DropdownMenuItem(
                                      value: null,
                                      child: Text('Not set'),
                                    ),
                                    DropdownMenuItem(
                                      value: backend.Sex.female,
                                      child: Text('Female'),
                                    ),
                                    DropdownMenuItem(
                                      value: backend.Sex.male,
                                      child: Text('Male'),
                                    ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) => setState(() => _sex = v),
                                ),
                                const SizedBox(height: 14),
                                Row(
                                  children: [
                                    Expanded(
                                      child: TextFormField(
                                        controller: _heightController,
                                        enabled: !_busy,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        decoration: _decoration(
                                          label: 'Height (cm)',
                                          hint: '50–272',
                                        ),
                                        validator: (v) =>
                                            Validators.optionalDoubleInRange(
                                          v,
                                          min: 50,
                                          max: 272,
                                          label: 'Height',
                                          unit: 'cm',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: TextFormField(
                                        controller: _weightController,
                                        enabled: !_busy,
                                        keyboardType: const TextInputType
                                            .numberWithOptions(decimal: true),
                                        decoration: _decoration(
                                          label: 'Weight (kg)',
                                          hint: '20–400',
                                        ),
                                        validator: (v) =>
                                            Validators.optionalDoubleInRange(
                                          v,
                                          min: 20,
                                          max: 400,
                                          label: 'Weight',
                                          unit: 'kg',
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          AppCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                DropdownButtonFormField<backend.ActivityLevel>(
                                  initialValue: _activityLevel,
                                  isExpanded: true,
                                  decoration:
                                      _decoration(label: 'Activity level'),
                                  items: [
                                    for (final level
                                        in backend.ActivityLevel.values)
                                      DropdownMenuItem(
                                        value: level,
                                        child: Text(
                                          _activityLabel(level),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                  ],
                                  onChanged: _busy
                                      ? null
                                      : (v) {
                                          if (v != null) {
                                            setState(() => _activityLevel = v);
                                          }
                                        },
                                ),
                                const SizedBox(height: 16),
                                Text('Goal', style: AppTextStyles.caption),
                                const SizedBox(height: 8),
                                SegmentedToggle<backend.GoalType>(
                                  options: backend.GoalType.values,
                                  selected: _goalType,
                                  labelBuilder: _goalLabel,
                                  onChanged: (g) {
                                    if (!_busy) setState(() => _goalType = g);
                                  },
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SizedBox(
                width: double.infinity,
                child: PrimaryButton(
                  label: _saving ? 'Saving...' : 'Save Changes',
                  onPressed: _busy ? null : _save,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _decoration({
    required String label,
    String? hint,
    Widget? suffixIcon,
  }) {
    OutlineInputBorder border(Color color, {double width = 1.2}) =>
        OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.md),
          borderSide: BorderSide(color: color, width: width),
        );

    return InputDecoration(
      labelText: label,
      hintText: hint,
      labelStyle: AppTextStyles.subtitle,
      hintStyle: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
      suffixIcon: suffixIcon,
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      enabledBorder: border(AppColors.divider),
      disabledBorder: border(AppColors.divider),
      focusedBorder: border(AppColors.primary, width: 1.5),
      errorBorder: border(AppColors.error),
      focusedErrorBorder: border(AppColors.error, width: 1.5),
    );
  }
}
