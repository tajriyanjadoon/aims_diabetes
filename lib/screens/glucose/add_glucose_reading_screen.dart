import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/glucose_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/glucose/when_selector.dart';

/// Add Glucose Reading screen (Figma `17 · Add Glucose Reading`, node `59:258`).
///
/// Collects a blood glucose value (mg/dL), reading context ("When"), date &
/// time, and optional notes, validates the entered value via
/// [AppValidators.glucoseValue], and persists through [GlucoseProvider].
class AddGlucoseReadingScreen extends StatefulWidget {
  const AddGlucoseReadingScreen({super.key});

  @override
  State<AddGlucoseReadingScreen> createState() =>
      _AddGlucoseReadingScreenState();
}

class _AddGlucoseReadingScreenState extends State<AddGlucoseReadingScreen> {
  final _valueController = TextEditingController();
  final _notesController = TextEditingController();
  final _valueFocusNode = FocusNode();

  String _selectedWhen = WhenSelector.defaultOptions.first;
  DateTime _selectedDateTime = DateTime.now();
  String? _valueError;

  @override
  void dispose() {
    _valueController.dispose();
    _notesController.dispose();
    _valueFocusNode.dispose();
    super.dispose();
  }

  String _formatDateTime(DateTime dateTime) {
    final local = dateTime.toLocal();
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(local.year, local.month, local.day);
    final diffDays = today.difference(date).inDays;

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];

    final dayLabel = switch (diffDays) {
      0 => 'Today',
      1 => 'Yesterday',
      _ => '${months[local.month - 1]} ${local.day}, ${local.year}',
    };

    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$dayLabel, $hour12:$minute $period';
  }

  Future<void> _pickDateTime() async {
    FocusScope.of(context).unfocus();

    final now = DateTime.now();
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: _selectedDateTime.isAfter(now) ? now : _selectedDateTime,
      firstDate: DateTime(2020),
      lastDate: now,
    );
    if (pickedDate == null || !mounted) return;

    final pickedTime = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_selectedDateTime),
    );
    if (pickedTime == null || !mounted) return;

    setState(() {
      _selectedDateTime = DateTime(
        pickedDate.year,
        pickedDate.month,
        pickedDate.day,
        pickedTime.hour,
        pickedTime.minute,
      );
    });
  }

  Future<void> _onSavePressed() async {
    final provider = context.read<GlucoseProvider>();
    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();

    final validationError = AppValidators.glucoseValue(_valueController.text);
    if (validationError != null) {
      setState(() => _valueError = validationError);
      return;
    }

    setState(() => _valueError = null);

    final parsedValue = double.parse(_valueController.text.trim());
    final rawNotes = _notesController.text.trim();

    final ok = await provider.addReading(
      measurementType: _selectedWhen,
      glucoseValue: parsedValue,
      notes: rawNotes.isEmpty ? null : rawNotes,
      recordedAt: _selectedDateTime,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Reading added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message =
          provider.errorMessage ?? 'Unable to save reading. Please try again.';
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
    final isSaving = context.select<GlucoseProvider, bool>((p) => p.isSaving);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AddReadingAppBar(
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
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── Hero Numeric Value Card ─────────────────────────────
                    _HeroValueCard(
                      controller: _valueController,
                      focusNode: _valueFocusNode,
                      errorText: _valueError,
                      enabled: !isSaving,
                      onChanged: (_) {
                        if (_valueError != null) {
                          setState(() => _valueError = null);
                        }
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // ── When Selector ───────────────────────────────────────
                    Text(
                      'When',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    WhenSelector(
                      selected: _selectedWhen,
                      enabled: !isSaving,
                      onChanged: (value) {
                        setState(() => _selectedWhen = value);
                      },
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // ── Date & Time Field ───────────────────────────────────
                    Text(
                      'Date & time',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Material(
                      color: colors.bgSurface,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      child: InkWell(
                        key: const Key('add_glucose_datetime_field'),
                        onTap: isSaving ? null : _pickDateTime,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: Container(
                          height: 52,
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.md,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(AppRadius.sm),
                            border: Border.all(
                              color: colors.borderDefault,
                              width: 1.5,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  _formatDateTime(_selectedDateTime),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: AppTextStyles.bodyDefault.copyWith(
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 18,
                                color: colors.textTertiary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // ── Notes Field (Optional) ──────────────────────────────
                    AppTextField(
                      key: const Key('add_glucose_notes_field'),
                      label: 'Notes',
                      hintText: 'Add a note (optional)',
                      controller: _notesController,
                      enabled: !isSaving,
                      textInputAction: TextInputAction.done,
                    ),
                  ],
                ),
              ),
            ),
            _StickySaveBar(
              isLoading: isSaving,
              onSavePressed: _onSavePressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddReadingAppBar extends StatelessWidget {
  const _AddReadingAppBar({required this.onBack});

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
              key: const Key('add_glucose_back_button'),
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
              'Add Reading',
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

class _HeroValueCard extends StatelessWidget {
  const _HeroValueCard({
    required this.controller,
    required this.focusNode,
    required this.errorText,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String? errorText;
  final bool enabled;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hasError = errorText != null && errorText!.isNotEmpty;

    return GestureDetector(
      onTap: enabled ? () => focusNode.requestFocus() : null,
      child: Container(
        key: const Key('add_glucose_hero_card'),
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.lg,
          vertical: AppSpacing.xl,
        ),
        decoration: BoxDecoration(
          color: colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(
            color: hasError ? colors.dangerFill : colors.borderSubtle,
            width: hasError ? 1.5 : 1.0,
          ),
          boxShadow: [
            BoxShadow(
              color: colors.textPrimary.withValues(alpha: 0.05),
              blurRadius: AppSpacing.md,
              offset: const Offset(0, AppSpacing.xxs),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 52,
              height: 52,
              decoration: BoxDecoration(
                color: colors.bgPrimarySubtle,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.water_drop_outlined,
                color: colors.textBrand,
                size: 26,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minWidth: 72, maxWidth: 140),
                  child: IntrinsicWidth(
                    child: TextField(
                      key: const Key('add_glucose_value_field'),
                      controller: controller,
                      focusNode: focusNode,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(3),
                      ],
                      onChanged: onChanged,
                      style: AppTextStyles.displayNumber.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: '112',
                        hintStyle: AppTextStyles.displayNumber.copyWith(
                          color: colors.textTertiary.withValues(alpha: 0.5),
                        ),
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        errorBorder: InputBorder.none,
                        focusedErrorBorder: InputBorder.none,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'mg/dL',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
            if (hasError) ...[
              const SizedBox(height: AppSpacing.xs),
              Text(
                errorText!,
                textAlign: TextAlign.center,
                style: AppTextStyles.captionDefault.copyWith(
                  color: colors.dangerText,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _StickySaveBar extends StatelessWidget {
  const _StickySaveBar({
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
            key: const Key('add_glucose_save_button'),
            text: 'Save reading',
            isLoading: isLoading,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}
