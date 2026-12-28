import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/exercise_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/exercise/intensity_selector.dart';

/// Log Workout screen (Figma `19 · Log Workout`, node `59:358`).
///
/// Collects a workout activity chip (`Walk`, `Run`, `Cycle`, `Yoga`, `Gym`,
/// `Swim`), required duration in minutes, optional calories burned, intensity
/// (`Low`, `Moderate`, `High`), and time today (defaulting to `"Now"`),
/// validates via [AppValidators], and persists through [ExerciseProvider].
class LogWorkoutScreen extends StatefulWidget {
  const LogWorkoutScreen({
    super.key,
    this.clock,
  });

  /// Optional clock override for deterministic time validation in tests.
  final DateTime Function()? clock;

  @override
  State<LogWorkoutScreen> createState() => _LogWorkoutScreenState();
}

class _LogWorkoutScreenState extends State<LogWorkoutScreen> {
  static const List<String> _activities = <String>[
    'Walk',
    'Run',
    'Cycle',
    'Yoga',
    'Gym',
    'Swim',
  ];

  final _formKey = GlobalKey<FormState>();
  final _durationController = TextEditingController();
  final _caloriesController = TextEditingController();

  String _selectedActivity = _activities.first;
  String _selectedIntensity = IntensitySelector.defaultOptions[1]; // Moderate
  TimeOfDay? _pickedTime;
  String? _timeError;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void dispose() {
    _durationController.dispose();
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

  DateTime _resolvePerformedAt({DateTime? now}) {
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
    final timeError =
        AppValidators.exercisePerformedAt(candidate, now: checkNow);
    setState(() {
      _pickedTime = picked;
      _timeError = timeError;
    });
  }

  String _mapBackendErrorMessage(String? rawMessage) {
    final trimmed = rawMessage?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Unable to log workout. Please try again.';
    }
    final lower = trimmed.toLowerCase();
    if (lower.contains('future')) {
      return AppValidators.exerciseFutureTimeError;
    }
    if (lower.contains('7 day') || lower.contains('older than 7')) {
      return AppValidators.exerciseTooOldTimeError;
    }
    return trimmed;
  }

  Future<void> _onSavePressed() async {
    final provider = context.read<ExerciseProvider>();
    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();

    final formValid = _formKey.currentState?.validate() ?? false;
    final now = _now();
    final performedAt = _resolvePerformedAt(now: now);
    final timeError =
        AppValidators.exercisePerformedAt(performedAt, now: now);

    if (!formValid || timeError != null) {
      setState(() => _timeError = timeError);
      return;
    }

    setState(() => _timeError = null);

    final durationMin = int.parse(_durationController.text.trim());
    final caloriesText = _caloriesController.text.trim();
    final int? calories =
        caloriesText.isEmpty ? null : int.parse(caloriesText);

    final ok = await provider.addWorkout(
      activity: _selectedActivity,
      durationMin: durationMin,
      calories: calories,
      intensity: _selectedIntensity,
      performedAt: performedAt,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Workout added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message = _mapBackendErrorMessage(provider.errorMessage);
      if (message == AppValidators.exerciseFutureTimeError ||
          message == AppValidators.exerciseTooOldTimeError) {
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
    final isSaving = context.select<ExerciseProvider, bool>((p) => p.isSaving);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _LogWorkoutAppBar(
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
                      // ── Activity Chips ────────────────────────────────────
                      Text(
                        'Activity',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 1),
                      Wrap(
                        key: const Key('log_workout_activity_chips'),
                        spacing: AppSpacing.xs,
                        runSpacing: AppSpacing.xs,
                        children: [
                          for (final activity in _activities)
                            _ActivityChip(
                              key: Key(
                                'log_workout_activity_${activity.toLowerCase()}',
                              ),
                              label: activity,
                              isSelected: _selectedActivity == activity,
                              enabled: !isSaving,
                              onTap: () =>
                                  setState(() => _selectedActivity = activity),
                            ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Duration & Calories Row ───────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              key: const Key('log_workout_duration_field'),
                              label: 'Duration (min)',
                              hintText: '30',
                              controller: _durationController,
                              validator: AppValidators.workoutDurationMin,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              key: const Key('log_workout_calories_field'),
                              label: 'Calories (kcal)',
                              hintText: 'Optional',
                              controller: _caloriesController,
                              validator: AppValidators.workoutCalories,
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

                      // ── Intensity Segmented Control ───────────────────────
                      Text(
                        'Intensity',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      IntensitySelector(
                        selected: _selectedIntensity,
                        enabled: !isSaving,
                        onChanged: (value) =>
                            setState(() => _selectedIntensity = value),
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
                          key: const Key('log_workout_time_field'),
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
                          key: const Key('log_workout_time_error'),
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
            _StickySaveWorkoutBar(
              isLoading: isSaving,
              onSavePressed: _onSavePressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _LogWorkoutAppBar extends StatelessWidget {
  const _LogWorkoutAppBar({required this.onBack});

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
              key: const Key('log_workout_back_button'),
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
              'Log Workout',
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

class _ActivityChip extends StatelessWidget {
  const _ActivityChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: isSelected ? colors.bgPrimary : colors.bgSurface,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs + 2,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.full),
            border: isSelected
                ? null
                : Border.all(color: colors.borderDefault, width: 1.5),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.bgPrimary.withValues(alpha: 0.28),
                      blurRadius: AppSpacing.md,
                      offset: const Offset(0, AppSpacing.xs),
                    ),
                  ]
                : null,
          ),
          child: Text(
            label,
            style: AppTextStyles.labelStrong.copyWith(
              color: isSelected ? colors.textOnPrimary : colors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _StickySaveWorkoutBar extends StatelessWidget {
  const _StickySaveWorkoutBar({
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
            key: const Key('log_workout_save_button'),
            text: 'Save workout',
            isLoading: isLoading,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}
