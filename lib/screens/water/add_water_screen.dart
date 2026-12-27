import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/validators.dart';
import '../../providers/water_provider.dart';
import '../../widgets/common/primary_button.dart';

/// Add Water screen (Figma `20 · Add Water`, node `59:416`).
///
/// Collects a water intake amount in milliliters (via preset chips or custom
/// numeric entry) and a time today (defaulting to "Now"), validates via
/// [AppValidators.waterAmountMl], and persists through [WaterProvider].
class AddWaterScreen extends StatefulWidget {
  const AddWaterScreen({
    super.key,
    this.initialCustomMode = false,
    this.clock,
  });

  /// When `true`, opens with the "Custom" chip selected and focuses the input.
  final bool initialCustomMode;

  /// Optional clock override for deterministic time validation in tests.
  final DateTime Function()? clock;

  @override
  State<AddWaterScreen> createState() => _AddWaterScreenState();
}

class _AddWaterScreenState extends State<AddWaterScreen> {
  static const List<int> _presetAmounts = <int>[250, 500, 750];

  late final TextEditingController _amountController;
  final _amountFocusNode = FocusNode();

  /// Selected preset amount in mL, or `null` when "Custom" is active.
  int? _selectedPreset;
  TimeOfDay? _pickedTime;
  String? _amountError;
  String? _timeError;

  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    if (widget.initialCustomMode) {
      _selectedPreset = null;
      _amountController = TextEditingController();
    } else {
      _selectedPreset = _presetAmounts.first;
      _amountController = TextEditingController(text: '${_presetAmounts.first}');
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _amountFocusNode.dispose();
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

  DateTime _resolveRecordedAt({DateTime? now}) {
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
    final timeError = AppValidators.waterRecordedAt(candidate, now: checkNow);
    setState(() {
      _pickedTime = picked;
      _timeError = timeError;
    });
  }

  void _selectPreset(int amountMl) {
    setState(() {
      _selectedPreset = amountMl;
      _amountError = null;
      _amountController.text = '$amountMl';
      _amountController.selection = TextSelection.collapsed(
        offset: _amountController.text.length,
      );
    });
  }

  void _selectCustom() {
    setState(() {
      _selectedPreset = null;
      _amountError = null;
      _amountController.clear();
    });
    _amountFocusNode.requestFocus();
  }

  void _onAmountChanged(String value) {
    final parsed = int.tryParse(value.trim());
    setState(() {
      if (_amountError != null) _amountError = null;
      _selectedPreset =
          parsed != null && _presetAmounts.contains(parsed) ? parsed : null;
    });
  }

  String _mapBackendErrorMessage(String? rawMessage) {
    final trimmed = rawMessage?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      return 'Unable to log water. Please try again.';
    }
    final lower = trimmed.toLowerCase();
    if (lower.contains('future')) {
      return AppValidators.waterFutureTimeError;
    }
    if (lower.contains('24 hour') || lower.contains('older than 24')) {
      return AppValidators.waterTooOldTimeError;
    }
    return trimmed;
  }

  Future<void> _onSavePressed() async {
    final provider = context.read<WaterProvider>();
    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();

    final now = _now();
    final recordedAt = _resolveRecordedAt(now: now);
    final amountError = AppValidators.waterAmountMl(_amountController.text);
    final timeError = AppValidators.waterRecordedAt(recordedAt, now: now);

    if (amountError != null || timeError != null) {
      setState(() {
        _amountError = amountError;
        _timeError = timeError;
      });
      return;
    }

    setState(() {
      _amountError = null;
      _timeError = null;
    });

    final amountMl = int.parse(_amountController.text.trim());
    final ok = await provider.addWater(
      amountMl,
      recordedAt: recordedAt,
    );

    if (!mounted) return;

    if (ok) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Water added'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message = _mapBackendErrorMessage(provider.errorMessage);
      if (message == AppValidators.waterFutureTimeError ||
          message == AppValidators.waterTooOldTimeError) {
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
    final isSaving = context.select<WaterProvider, bool>((p) => p.isSaving);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _AddWaterAppBar(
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
                    // ── Hero Numeric Amount Card ────────────────────────────
                    _HeroAmountCard(
                      controller: _amountController,
                      focusNode: _amountFocusNode,
                      autofocus: widget.initialCustomMode,
                      errorText: _amountError,
                      enabled: !isSaving,
                      onChanged: _onAmountChanged,
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // ── Quick Amount Chips ──────────────────────────────────
                    Text(
                      'Quick amount',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs + 1),
                    Wrap(
                      key: const Key('add_water_quick_chips'),
                      spacing: AppSpacing.xs,
                      runSpacing: AppSpacing.xs,
                      children: [
                        for (final amount in _presetAmounts)
                          _QuickAmountChip(
                            key: Key('add_water_chip_$amount'),
                            label: '$amount mL',
                            isSelected: _selectedPreset == amount,
                            enabled: !isSaving,
                            onTap: () => _selectPreset(amount),
                          ),
                        _QuickAmountChip(
                          key: const Key('add_water_chip_custom'),
                          label: 'Custom',
                          isSelected: _selectedPreset == null,
                          enabled: !isSaving,
                          onTap: _selectCustom,
                        ),
                      ],
                    ),

                    const SizedBox(height: AppSpacing.lg),

                    // ── Time Field ──────────────────────────────────────────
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
                        key: const Key('add_water_time_field'),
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
                        key: const Key('add_water_time_error'),
                        style: AppTextStyles.captionDefault.copyWith(
                          color: colors.dangerText,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            _StickySaveWaterBar(
              isLoading: isSaving,
              onSavePressed: _onSavePressed,
            ),
          ],
        ),
      ),
    );
  }
}

class _AddWaterAppBar extends StatelessWidget {
  const _AddWaterAppBar({required this.onBack});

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
              key: const Key('add_water_back_button'),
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
              'Add Water',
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

class _HeroAmountCard extends StatelessWidget {
  const _HeroAmountCard({
    required this.controller,
    required this.focusNode,
    required this.autofocus,
    required this.errorText,
    required this.enabled,
    required this.onChanged,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool autofocus;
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
        key: const Key('add_water_hero_card'),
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
                color: colors.infoSubtle,
                borderRadius: BorderRadius.circular(AppRadius.md),
              ),
              child: Icon(
                Icons.water_drop_outlined,
                color: colors.infoFill,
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
                  constraints: const BoxConstraints(minWidth: 72, maxWidth: 160),
                  child: IntrinsicWidth(
                    child: TextField(
                      key: const Key('add_water_amount_field'),
                      controller: controller,
                      focusNode: focusNode,
                      autofocus: autofocus,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      textAlign: TextAlign.center,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(4),
                      ],
                      onChanged: onChanged,
                      style: AppTextStyles.displayNumber.copyWith(
                        color: colors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        hintText: '250',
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
                  'mL',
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

class _QuickAmountChip extends StatelessWidget {
  const _QuickAmountChip({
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

class _StickySaveWaterBar extends StatelessWidget {
  const _StickySaveWaterBar({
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
            key: const Key('add_water_save_button'),
            text: 'Add water',
            isLoading: isLoading,
            onPressed: onSavePressed,
          ),
        ),
      ),
    );
  }
}
