import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../models/medication_model.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/medication/frequency_selector.dart';

/// Add / Edit Medication screen (Figma `21 · Add Medication`, node `59:459`).
///
/// Collects medication name, dose, form, schedule frequency (`Once daily`,
/// `Twice daily`, `3× daily`), frequency-synced scheduled times editable via
/// `showTimePicker`, and a reminders toggle.
///
/// - When [existingMedication] is `null`, creates a new regimen via
///   [MedicationProvider.addMedication] (`POST /medications`) with a
///   duplicate-name guard offering to edit the existing regimen instead.
/// - When [existingMedication] is provided, prefills all fields and saves via
///   [MedicationProvider.updateMedication] (`PUT /medications/{id}`).
class AddMedicationScreen extends StatefulWidget {
  const AddMedicationScreen({
    super.key,
    this.existingMedication,
  });

  /// Existing regimen to edit (`PUT /medications/{id}`), or `null` to add new.
  final Medication? existingMedication;

  @override
  State<AddMedicationScreen> createState() => _AddMedicationScreenState();
}

class _AddMedicationScreenState extends State<AddMedicationScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _doseController = TextEditingController();
  final _formController = TextEditingController(text: 'Tablet');

  Medication? _editingMedication;
  String _selectedFrequency = FrequencySelector.defaultOptions[1]; // Twice daily
  List<TimeOfDay> _times = _defaultTimesForFrequency(
    FrequencySelector.defaultOptions[1],
  );
  bool _remindersEnabled = true;

  bool get _isEditMode => _editingMedication != null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existingMedication;
    if (existing != null) {
      _applyMedicationToFields(existing);
    }
  }

  void _applyMedicationToFields(Medication medication) {
    _editingMedication = medication;
    _nameController.text = medication.name;
    _doseController.text = medication.dosage;
    _formController.text =
        medication.form.trim().isNotEmpty ? medication.form : 'Tablet';
    _selectedFrequency = _resolveFrequencyOption(
      medication.frequency,
      medication.times.length,
    );
    _times = medication.times.isNotEmpty
        ? medication.times.map(_parseTimeOfDay).toList()
        : _defaultTimesForFrequency(_selectedFrequency);
    _remindersEnabled = medication.remindersEnabled;
  }

  static String _resolveFrequencyOption(String raw, int timesCount) {
    if (FrequencySelector.defaultOptions.contains(raw)) return raw;
    final lower = raw.trim().toLowerCase().replaceAll('×', 'x');
    if (lower == 'once_daily' || lower == 'once daily') {
      return FrequencySelector.defaultOptions[0];
    }
    if (lower == 'twice_daily' || lower == 'twice daily') {
      return FrequencySelector.defaultOptions[1];
    }
    if (lower == 'three_times_daily' ||
        lower == 'three times daily' ||
        lower == '3x daily') {
      return FrequencySelector.defaultOptions[2];
    }
    if (timesCount == 1) return FrequencySelector.defaultOptions[0];
    if (timesCount >= 3) return FrequencySelector.defaultOptions[2];
    return FrequencySelector.defaultOptions[1];
  }

  static TimeOfDay _parseTimeOfDay(String raw) {
    final trimmed = raw.trim().toUpperCase();
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?(?:\s*(AM|PM))?$')
        .firstMatch(trimmed);
    if (match == null) return const TimeOfDay(hour: 8, minute: 0);
    var hour = int.tryParse(match.group(1)!) ?? 8;
    final minute = (int.tryParse(match.group(2)!) ?? 0).clamp(0, 59);
    final period = match.group(3);
    if (period == 'AM') {
      if (hour == 12) hour = 0;
    } else if (period == 'PM') {
      if (hour < 12) hour += 12;
    }
    return TimeOfDay(hour: hour.clamp(0, 23), minute: minute);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _doseController.dispose();
    _formController.dispose();
    super.dispose();
  }

  static List<TimeOfDay> _defaultTimesForFrequency(String frequency) {
    switch (frequency) {
      case 'Once daily':
        return <TimeOfDay>[const TimeOfDay(hour: 8, minute: 0)];
      case '3× daily':
        return <TimeOfDay>[
          const TimeOfDay(hour: 8, minute: 0),
          const TimeOfDay(hour: 14, minute: 0),
          const TimeOfDay(hour: 20, minute: 0),
        ];
      case 'Twice daily':
      default:
        return <TimeOfDay>[
          const TimeOfDay(hour: 8, minute: 0),
          const TimeOfDay(hour: 20, minute: 0),
        ];
    }
  }

  static String _formatDisplayTime(TimeOfDay time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final minute = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  static String _format24HourTime(TimeOfDay time) {
    final hour = time.hour.toString().padLeft(2, '0');
    final minute = time.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  String _formattedTimesSummary() => _times.map(_formatDisplayTime).join(', ');

  void _onFrequencyChanged(String frequency) {
    if (frequency == _selectedFrequency) return;
    setState(() {
      _selectedFrequency = frequency;
      _times = _defaultTimesForFrequency(frequency);
    });
  }

  Future<void> _editTimeAt(int index) async {
    if (index < 0 || index >= _times.length) return;
    FocusScope.of(context).unfocus();

    final picked = await showTimePicker(
      context: context,
      initialTime: _times[index],
    );
    if (picked == null || !mounted) return;

    setState(() {
      final updated = List<TimeOfDay>.of(_times);
      updated[index] = picked;
      _times = updated;
    });
  }

  Future<void> _onSavePressed() async {
    final provider = context.read<MedicationProvider>();
    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_times.isEmpty) return;

    final trimmedName = _nameController.text.trim();
    final trimmedDose = _doseController.text.trim();
    final formText = _formController.text.trim();
    final resolvedForm = formText.isEmpty ? 'Tablet' : formText;
    final formattedTimes =
        _times.map(_format24HourTime).toList(growable: false);

    if (_isEditMode) {
      final editing = _editingMedication!;
      final ok = await provider.updateMedication(
        editing.id,
        name: trimmedName,
        dosage: trimmedDose,
        form: resolvedForm,
        frequency: _selectedFrequency,
        times: formattedTimes,
        remindersEnabled: _remindersEnabled,
        notes: editing.notes,
      );

      if (!mounted) return;

      if (ok) {
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            const SnackBar(
              content: Text('Medication updated'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        Navigator.of(context).pop(true);
      } else {
        final message = provider.errorMessage ??
            'Unable to update medication. Please try again.';
        ScaffoldMessenger.of(context)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text(message),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
      return;
    }

    // ADD mode duplicate guard: prevent silently creating a second row with
    // the same name (trimmed, case-insensitive) and offer to edit instead.
    final duplicate = provider.findByName(trimmedName);
    if (duplicate != null) {
      final editExisting = await _showDuplicateMedicationDialog(duplicate);
      if (editExisting == true && mounted) {
        setState(() => _applyMedicationToFields(duplicate));
      }
      return;
    }

    final ok = await provider.addMedication(
      name: trimmedName,
      dosage: trimmedDose,
      form: resolvedForm,
      frequency: _selectedFrequency,
      times: formattedTimes,
      remindersEnabled: _remindersEnabled,
      notes: null,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Medication added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message =
          provider.errorMessage ?? 'Unable to add medication. Please try again.';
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

  Future<bool?> _showDuplicateMedicationDialog(Medication existing) {
    final colors = context.appColors;
    return showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        key: const Key('medication_duplicate_dialog'),
        backgroundColor: colors.bgSurface,
        title: Text(
          'Medication already exists',
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
        ),
        content: Text(
          '${existing.name} is already in your medications. Would you like to edit it instead?',
          style: AppTextStyles.bodyDefault.copyWith(
            color: colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            key: const Key('medication_duplicate_cancel_button'),
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: AppTextStyles.labelStrong.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            key: const Key('medication_duplicate_edit_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Edit existing',
              style: AppTextStyles.labelStrong.copyWith(
                color: colors.textBrand,
              ),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isSaving = context.select<MedicationProvider, bool>(
      (p) => p.isSaving,
    );

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AddMedicationAppBar(
              title: _isEditMode ? 'Edit Medication' : 'Add Medication',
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
                      // ── Medication Name ───────────────────────────────────
                      AppTextField(
                        key: const Key('add_medication_name_field'),
                        label: 'Medication name',
                        hintText: 'Metformin',
                        controller: _nameController,
                        validator: AppValidators.medicationName,
                        textInputAction: TextInputAction.next,
                        enabled: !isSaving,
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Dose & Form Row ───────────────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              key: const Key('add_medication_dose_field'),
                              label: 'Dose',
                              hintText: '500 mg',
                              controller: _doseController,
                              validator: AppValidators.medicationDose,
                              textInputAction: TextInputAction.next,
                              enabled: !isSaving,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              key: const Key('add_medication_form_field'),
                              label: 'Form',
                              hintText: 'Tablet',
                              controller: _formController,
                              textInputAction: TextInputAction.done,
                              enabled: !isSaving,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Frequency Segmented Control ───────────────────────
                      Text(
                        'Frequency',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs + 1),
                      FrequencySelector(
                        selected: _selectedFrequency,
                        enabled: !isSaving,
                        onChanged: _onFrequencyChanged,
                      ),

                      const SizedBox(height: AppSpacing.lg),

                      // ── Times Field + Individual Slot Chips ───────────────
                      Text(
                        'Times',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.xs),
                      Material(
                        color: colors.bgSurface,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                        child: InkWell(
                          key: const Key('add_medication_times_field'),
                          onTap: isSaving ? null : () => _editTimeAt(0),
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
                                    _formattedTimesSummary(),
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
                      if (_times.length > 1) ...[
                        const SizedBox(height: AppSpacing.xs),
                        Wrap(
                          spacing: AppSpacing.xs,
                          runSpacing: AppSpacing.xs,
                          children: [
                            for (var i = 0; i < _times.length; i++)
                              _TimeSlotChip(
                                key: Key('add_medication_time_slot_$i'),
                                label:
                                    'Dose ${i + 1} · ${_formatDisplayTime(_times[i])}',
                                enabled: !isSaving,
                                onTap: () => _editTimeAt(i),
                              ),
                          ],
                        ),
                      ],

                      const SizedBox(height: AppSpacing.lg),

                      // ── Reminders Toggle Card ─────────────────────────────
                      Container(
                        key: const Key('add_medication_reminders_card'),
                        padding: const EdgeInsets.fromLTRB(
                          AppSpacing.md,
                          AppSpacing.xs,
                          AppSpacing.sm,
                          AppSpacing.xs,
                        ),
                        decoration: BoxDecoration(
                          color: colors.bgSurface,
                          borderRadius: BorderRadius.circular(AppRadius.lg),
                          border: Border.all(color: colors.borderSubtle),
                          boxShadow: [
                            BoxShadow(
                              color: colors.textPrimary.withValues(alpha: 0.05),
                              blurRadius: AppSpacing.md,
                              offset: const Offset(0, AppSpacing.xxs),
                            ),
                          ],
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Reminders',
                                style: AppTextStyles.labelStrong.copyWith(
                                  color: colors.textPrimary,
                                ),
                              ),
                            ),
                            Switch(
                              key: const Key('add_medication_reminders_switch'),
                              value: _remindersEnabled,
                              activeTrackColor: colors.bgPrimary,
                              onChanged: isSaving
                                  ? null
                                  : (value) => setState(
                                        () => _remindersEnabled = value,
                                      ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _StickySaveMedicationBar(
              buttonText: _isEditMode ? 'Save changes' : 'Save medication',
              isLoading: isSaving,
              onSavePressed: _onSavePressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddMedicationAppBar extends StatelessWidget {
  const _AddMedicationAppBar({
    required this.title,
    required this.onBack,
  });

  final String title;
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
              key: const Key('add_medication_back_button'),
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
              title,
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

class _TimeSlotChip extends StatelessWidget {
  const _TimeSlotChip({
    super.key,
    required this.label,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: colors.bgPrimarySubtle,
      borderRadius: BorderRadius.circular(AppRadius.full),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.full),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm,
            vertical: AppSpacing.xxs + 2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.schedule_rounded,
                size: 14,
                color: colors.textBrand,
              ),
              const SizedBox(width: AppSpacing.xxs),
              Text(
                label,
                style: AppTextStyles.captionStrong.copyWith(
                  color: colors.textBrand,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _StickySaveMedicationBar extends StatelessWidget {
  const _StickySaveMedicationBar({
    required this.buttonText,
    required this.isLoading,
    required this.onSavePressed,
  });

  final String buttonText;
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
            key: const Key('add_medication_save_button'),
            text: buttonText,
            isLoading: isLoading,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}
