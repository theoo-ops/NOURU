import 'package:flutter/material.dart';
import 'package:nouru_backend/nouru_backend/nouru_backend.dart' as backend;
import 'package:provider/provider.dart';

import '../core/constants.dart';
import '../core/formatters.dart';
import '../core/theme/app_colors.dart';
import '../core/theme/app_theme.dart';
import '../core/validators.dart';
import '../providers/food_catalog_provider.dart';
import '../router/app_router.dart';
import '../widgets/app_card.dart';
import '../widgets/app_scaffold.dart';
import '../widgets/buttons.dart';
import '../widgets/feedback.dart';

/// Create or edit a user-defined custom food (`users/{uid}/customFoods/{id}`).
class CustomFoodFormScreen extends StatefulWidget {
  const CustomFoodFormScreen({
    super.key,
    this.foodId,
  });

  /// Null when creating a new food; set when editing an existing custom food.
  final String? foodId;

  @override
  State<CustomFoodFormScreen> createState() => _CustomFoodFormScreenState();
}

class _CustomFoodFormScreenState extends State<CustomFoodFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _brandController = TextEditingController();
  final _servingLabelController = TextEditingController(text: '1 serving');
  final _servingGramsController = TextEditingController();
  final _caloriesController = TextEditingController();
  final _proteinController = TextEditingController();
  final _carbsController = TextEditingController();
  final _fatController = TextEditingController();
  final _fiberController = TextEditingController();
  final _sugarController = TextEditingController();
  final _sodiumController = TextEditingController();

  String? _category;
  bool _initialized = false;
  bool _saving = false;
  bool _showMicros = false;

  bool get _isEditing => widget.foodId != null && widget.foodId!.isNotEmpty;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;

    if (_isEditing) {
      final existing =
          context.read<FoodCatalogProvider>().customFoodById(widget.foodId!);
      if (existing != null) {
        _populate(existing);
      }
    }
  }

  void _populate(backend.CustomFood food) {
    _nameController.text = food.name;
    _brandController.text = food.brand ?? '';
    _category = food.category;
    _servingLabelController.text = food.servingLabel;
    if (food.servingGrams != null) {
      _servingGramsController.text = Formatters.decimal(food.servingGrams!);
    }
    final n = food.nutrientsPerServing;
    _caloriesController.text = Formatters.decimal(n.calories);
    _proteinController.text = Formatters.decimal(n.protein);
    _carbsController.text = Formatters.decimal(n.carbs);
    _fatController.text = Formatters.decimal(n.fat);
    if (n.fiber > 0 || n.sugar > 0 || n.sodium > 0) {
      _showMicros = true;
      if (n.fiber > 0) _fiberController.text = Formatters.decimal(n.fiber);
      if (n.sugar > 0) _sugarController.text = Formatters.decimal(n.sugar);
      if (n.sodium > 0) _sodiumController.text = Formatters.decimal(n.sodium);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _brandController.dispose();
    _servingLabelController.dispose();
    _servingGramsController.dispose();
    _caloriesController.dispose();
    _proteinController.dispose();
    _carbsController.dispose();
    _fatController.dispose();
    _fiberController.dispose();
    _sugarController.dispose();
    _sodiumController.dispose();
    super.dispose();
  }

  double _parseDouble(TextEditingController c) =>
      double.tryParse(c.text.trim()) ?? 0;

  double? _parseOptionalDouble(TextEditingController c) {
    final t = c.text.trim();
    if (t.isEmpty) return null;
    return double.tryParse(t);
  }

  Future<void> _save() async {
    if (_saving) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _saving = true);
    final catalog = context.read<FoodCatalogProvider>();
    final food = backend.CustomFood(
      id: widget.foodId,
      name: _nameController.text.trim(),
      brand: _brandController.text.trim().isEmpty
          ? null
          : _brandController.text.trim(),
      category: _category,
      servingLabel: _servingLabelController.text.trim(),
      servingGrams: _parseOptionalDouble(_servingGramsController),
      nutrientsPerServing: backend.Nutrients(
        calories: _parseDouble(_caloriesController),
        protein: _parseDouble(_proteinController),
        carbs: _parseDouble(_carbsController),
        fat: _parseDouble(_fatController),
        fiber: _parseDouble(_fiberController),
        sugar: _parseDouble(_sugarController),
        sodium: _parseDouble(_sodiumController),
      ),
    );

    bool ok;
    if (_isEditing) {
      ok = await catalog.updateCustomFood(widget.foodId!, food);
    } else {
      final created = await catalog.createCustomFood(food);
      ok = created != null;
    }

    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      showAppSnackBar(
        context,
        _isEditing
            ? 'Updated "${food.name}".'
            : 'Saved "${food.name}" to My foods.',
      );
      popOr(context, AppRoutes.foodDatabase);
    } else {
      showAppSnackBar(
        context,
        catalog.actionError ?? 'Could not save custom food.',
      );
    }
  }

  Future<void> _confirmDelete() async {
    if (!_isEditing || _saving) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Text('Delete custom food?', style: AppTextStyles.sectionTitle),
        content: Text(
          'This removes "${_nameController.text.trim()}" from My foods. Meals you already logged will keep their saved nutrition totals.',
          style: AppTextStyles.subtitle,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: AppColors.error),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() => _saving = true);
    final catalog = context.read<FoodCatalogProvider>();
    final ok = await catalog.deleteCustomFood(widget.foodId!);
    if (!mounted) return;
    setState(() => _saving = false);

    if (ok) {
      showAppSnackBar(context, 'Deleted custom food.');
      popOr(context, AppRoutes.foodDatabase);
    } else {
      showAppSnackBar(
        context,
        catalog.actionError ?? 'Could not delete custom food.',
      );
    }
  }

  InputDecoration _fieldDecoration(String label, {String? hint, String? suffix}) {
    return InputDecoration(
      labelText: label,
      hintText: hint,
      suffixText: suffix,
      labelStyle: AppTextStyles.caption.copyWith(fontSize: 12),
      hintStyle: AppTextStyles.caption.copyWith(color: AppColors.textMuted),
      filled: true,
      fillColor: AppColors.background,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.divider),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final categories = ['Custom', ...backend.pinoyFoodCategories];

    return ShellPage(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 0),
            child: Row(
              children: [
                const AppBackButton(fallbackLocation: AppRoutes.foodDatabase),
                Expanded(
                  child: Text(
                    _isEditing ? 'Edit custom food' : 'Add custom food',
                    style: AppTextStyles.screenTitle,
                  ),
                ),
                if (_isEditing)
                  IconButton(
                    tooltip: 'Delete custom food',
                    onPressed: _saving ? null : _confirmDelete,
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: AppColors.error,
                  ),
              ],
            ),
          ),
          Expanded(
            child: Form(
              key: _formKey,
              child: ListView(
                padding: AppSpacing.page,
                children: [
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Food details', style: AppTextStyles.cardTitle),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _nameController,
                          enabled: !_saving,
                          textCapitalization: TextCapitalization.sentences,
                          decoration: _fieldDecoration(
                            'Food name *',
                            hint: 'e.g. Homemade champorado',
                          ),
                          validator: (v) => Validators.requiredText(
                            v,
                            label: 'Food name',
                            maxLength: 120,
                          ),
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _brandController,
                          enabled: !_saving,
                          textCapitalization: TextCapitalization.words,
                          decoration: _fieldDecoration(
                            'Brand or source (optional)',
                            hint: 'e.g. Homemade, Carinderia',
                          ),
                          validator: (v) => Validators.optionalText(
                            v,
                            label: 'Brand',
                            maxLength: 60,
                          ),
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String?>(
                          initialValue: categories.contains(_category) ? _category : null,
                          decoration: _fieldDecoration('Category (optional)'),
                          items: [
                            const DropdownMenuItem<String?>(
                              value: null,
                              child: Text('None'),
                            ),
                            for (final cat in categories)
                              DropdownMenuItem<String?>(
                                value: cat,
                                child: Text(cat),
                              ),
                          ],
                          onChanged: _saving
                              ? null
                              : (val) => setState(() => _category = val),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Serving size', style: AppTextStyles.cardTitle),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextFormField(
                                controller: _servingLabelController,
                                enabled: !_saving,
                                decoration: _fieldDecoration(
                                  'Serving label *',
                                  hint: '1 bowl, 1 piece',
                                ),
                                validator: (v) => Validators.requiredText(
                                  v,
                                  label: 'Serving label',
                                  maxLength: 60,
                                ),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: _servingGramsController,
                                enabled: !_saving,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: _fieldDecoration(
                                  'Weight',
                                  hint: '250',
                                  suffix: 'g',
                                ),
                                validator: (v) => Validators.optionalDoubleInRange(
                                  v,
                                  min: 1,
                                  max: 5000,
                                  label: 'Weight',
                                  unit: 'g',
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
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Nutrition per serving',
                          style: AppTextStyles.cardTitle,
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _caloriesController,
                          enabled: !_saving,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: _fieldDecoration(
                            'Calories *',
                            hint: '320',
                            suffix: 'kcal',
                          ),
                          validator: (v) => Validators.requiredDoubleInRange(
                            v,
                            min: 0,
                            max: 10000,
                            label: 'Calories',
                            unit: 'kcal',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: _proteinController,
                                enabled: !_saving,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: _fieldDecoration(
                                  'Protein *',
                                  hint: '0',
                                  suffix: 'g',
                                ),
                                validator: (v) => Validators.requiredDoubleInRange(
                                  v,
                                  min: 0,
                                  max: 1000,
                                  label: 'Protein',
                                  unit: 'g',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _carbsController,
                                enabled: !_saving,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: _fieldDecoration(
                                  'Carbs *',
                                  hint: '0',
                                  suffix: 'g',
                                ),
                                validator: (v) => Validators.requiredDoubleInRange(
                                  v,
                                  min: 0,
                                  max: 2000,
                                  label: 'Carbs',
                                  unit: 'g',
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _fatController,
                                enabled: !_saving,
                                keyboardType: const TextInputType.numberWithOptions(
                                  decimal: true,
                                ),
                                decoration: _fieldDecoration(
                                  'Fats *',
                                  hint: '0',
                                  suffix: 'g',
                                ),
                                validator: (v) => Validators.requiredDoubleInRange(
                                  v,
                                  min: 0,
                                  max: 1000,
                                  label: 'Fats',
                                  unit: 'g',
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton.icon(
                          onPressed: () =>
                              setState(() => _showMicros = !_showMicros),
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.accent,
                            padding: EdgeInsets.zero,
                          ),
                          icon: Icon(
                            _showMicros
                                ? Icons.expand_less_rounded
                                : Icons.expand_more_rounded,
                            size: 18,
                          ),
                          label: Text(
                            _showMicros
                                ? 'Hide optional nutrients'
                                : 'Add fiber, sugar & sodium (optional)',
                            style: AppTextStyles.caption.copyWith(
                              color: AppColors.accent,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (_showMicros) ...[
                          const SizedBox(height: 8),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _fiberController,
                                  enabled: !_saving,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: _fieldDecoration(
                                    'Fiber',
                                    hint: '0',
                                    suffix: 'g',
                                  ),
                                  validator: (v) =>
                                      Validators.optionalDoubleInRange(
                                    v,
                                    min: 0,
                                    max: 500,
                                    label: 'Fiber',
                                    unit: 'g',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _sugarController,
                                  enabled: !_saving,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: _fieldDecoration(
                                    'Sugar',
                                    hint: '0',
                                    suffix: 'g',
                                  ),
                                  validator: (v) =>
                                      Validators.optionalDoubleInRange(
                                    v,
                                    min: 0,
                                    max: 2000,
                                    label: 'Sugar',
                                    unit: 'g',
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: TextFormField(
                                  controller: _sodiumController,
                                  enabled: !_saving,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                                  decoration: _fieldDecoration(
                                    'Sodium',
                                    hint: '0',
                                    suffix: 'mg',
                                  ),
                                  validator: (v) =>
                                      Validators.optionalDoubleInRange(
                                    v,
                                    min: 0,
                                    max: 50000,
                                    label: 'Sodium',
                                    unit: 'mg',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
            child: SizedBox(
              width: double.infinity,
              child: PrimaryButton(
                label: _saving
                    ? 'Saving...'
                    : (_isEditing ? 'Save Changes' : 'Save Custom Food'),
                icon: _saving ? null : Icons.check_rounded,
                onPressed: _saving ? null : _save,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
