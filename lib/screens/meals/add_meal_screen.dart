import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/meal_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/meals/meal_type_selector.dart';
import '../vision_ai/vision_screen.dart';

/// Add Meal screen (Figma `18 · Add Meal`, node `59:305`).
///
/// Collects a meal type (`Breakfast`, `Lunch`, `Dinner`, `Snack`), food name,
/// carbs (g), calories (kcal), and time today (defaulting to `"Now"`),
/// validates via [AppValidators], and persists through [MealProvider].
/// Includes a `"Scan food with camera"` placeholder CTA for the separate
/// Vision AI module.
class AddMealScreen extends StatefulWidget {
  const AddMealScreen({
    super.key,
    this.clock,
  });

  /// Optional clock override for deterministic time validation in tests.
  final DateTime Function()? clock;

  @override
  State<AddMealScreen> createState() => _AddMealScreenState();
}

class _AddMealScreenState extends State<AddMealScreen> {
  final _formKey = GlobalKey<FormState>();
  final _foodNameController = TextEditingController();
  final _carbsController = TextEditingController();
  final _caloriesController = TextEditingController();

  String _selectedMealType = MealTypeSelector.defaultOptions.first; // Breakfast
  TimeOfDay? _pickedTime;
  String? _timeError;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void dispose() {
    _foodNameController.dispose();
    _carbsController.dispose();
    _caloriesController.dispose();
    super.dispose();
  }

  String _formatTimeLabel() {
    final time = _pickedTime;
    if (time == null) return 'Now';
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  DateTime _resolveLoggedAt({DateTime? now}) {
    final ref = now ?? _now();
    final time = _pickedTime;
    if (time == null) return ref;
    return DateTime(ref.year, ref.month, ref.day, time.hour, time.minute);
  }

  Future<void> _pickTime() async {
    FocusScope.of(context).unfocus();

    final now = _now();
    final picked = await showTimePicker(
      context: context,
      initialTime: _pickedTime ?? TimeOfDay.fromDateTime(now),
    );
    if (picked == null || !mounted) return;

    final checkNow = _now();
    final candidate = DateTime(
      checkNow.year,
      checkNow.month,
      checkNow.day,
      picked.hour,
      picked.minute,
    );
    final timeError = AppValidators.mealLoggedAt(candidate, now: checkNow);
    setState(() {
      _pickedTime = picked;
      _timeError = timeError;
    });
  }

  void _onScanFoodTap(BuildContext context) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const VisionScreen(),
      ),
    );
  }

  String _mapBackendErrorMessage(String? rawMessage) {
    final trimmed = rawMessage?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Unable to log meal. Please try again.';
    }
    if (trimmed.toLowerCase().contains('future')) {
      return AppValidators.mealFutureTimeError;
    }
    return trimmed;
  }

  Future<void> _onSavePressed() async {
    final provider = context.read<MealProvider>();
    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();

    final now = _now();
    final loggedAt = _resolveLoggedAt(now: now);
    final formValid = _formKey.currentState?.validate() ?? false;
    final timeError = AppValidators.mealLoggedAt(loggedAt, now: now);

    if (!formValid || timeError != null) {
      setState(() => _timeError = timeError);
      return;
    }

    if (_timeError != null) {
      setState(() => _timeError = null);
    }

    final carbsG = int.parse(_carbsController.text.trim());
    final calories = int.parse(_caloriesController.text.trim());

    final ok = await provider.addMeal(
      mealType: _selectedMealType,
      foodName: _foodNameController.text.trim(),
      carbsG: carbsG,
      calories: calories,
      loggedAt: loggedAt,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Meal added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message = _mapBackendErrorMessage(provider.errorMessage);
      if (message == AppValidators.mealFutureTimeError) {
        setState(() => _timeError = message);
      }
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isSaving = context.select<MealProvider, bool>((p) => p.isSaving);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AddMealAppBar(
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.sm,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Meal Type Segmented Control ───────────────────────
                      Text(
                        'Meal type',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 1),
                      MealTypeSelector(
                        selected: _selectedMealType,
                        enabled: !isSaving,
                        onChanged: (value) =>
                            setState(() => _selectedMealType = value),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Scan Food with Camera Placeholder CTA ─────────────
                      Material(
                        color: colors.bgLavender,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        child: InkWell(
                          key: const Key('add_meal_scan_button'),
                          onTap: isSaving ? null : () => _onScanFoodTap(context),
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm + 2,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(
                                  Icons.camera_alt_outlined,
                                  color: colors.textBrand,
                                  size: 20,
                                ),
                                const SizedBox(width: AppSpacing.xs + 1),
                                Flexible(
                                  child: Text(
                                    'Scan food with camera',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.labelButton.copyWith(
                                      color: colors.textBrand,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Food Name ─────────────────────────────────────────
                      AppTextField(
                        key: const Key('add_meal_food_name_field'),
                        label: 'Food name',
                        hintText: 'Oatmeal, berries & nuts',
                        controller: _foodNameController,
                        validator: AppValidators.foodName,
                        textInputAction: TextInputAction.next,
                        enabled: !isSaving,
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Carbs & Calories Row ──────────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              key: const Key('add_meal_carbs_field'),
                              label: 'Carbs (g)',
                              hintText: '45',
                              controller: _carbsController,
                              validator: AppValidators.mealCarbsG,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(4),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              key: const Key('add_meal_calories_field'),
                              label: 'Calories (kcal)',
                              hintText: '320',
                              controller: _caloriesController,
                              validator: AppValidators.mealCalories,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.done,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(5),
                              ],
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Time Field ────────────────────────────────────────
                      Text(
                        'Time',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Material(
                        color: colors.bgSurface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: InkWell(
                          key: const Key('add_meal_time_field'),
                          onTap: isSaving ? null : _pickTime,
                          borderRadius: BorderRadius.circular(AppRadius.sm),
                          child: Container(
                            height: 52,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.sm),
                              border: Border.all(
                                color: (_timeError != null &&
                                        _timeError!.isNotEmpty)
                                    ? colors.dangerFill
                                    : colors.borderDefault,
                                width: 1.5,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    _formatTimeLabel(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppTextStyles.bodyDefault.copyWith(
                                      color: colors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.xs),
                                Icon(
                                  Icons.schedule_rounded,
                                  size: 18,
                                  color: colors.textTertiary,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      if (_timeError != null && _timeError!.isNotEmpty) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Text(
                          _timeError!,
                          key: const Key('add_meal_time_error'),
                          style: AppTextStyles.captionDefault.copyWith(
                            color: colors.dangerText,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            _StickySaveMealBar(
              isLoading: isSaving,
              onSavePressed: _onSavePressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddMealAppBar extends StatelessWidget {
  const _AddMealAppBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: InkWell(
              key: const Key('add_meal_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Add Meal',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _StickySaveMealBar extends StatelessWidget {
  const _StickySaveMealBar({
    required this.isLoading,
    required this.onSavePressed,
  });

  final bool isLoading;
  final VoidCallback onSavePressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: PrimaryButton(
            key: const Key('add_meal_save_button'),
            text: 'Save meal',
            isLoading: isLoading,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}
