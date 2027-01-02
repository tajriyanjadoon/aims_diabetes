import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/medication_model.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/medication/medication_dose_tile.dart';
import '../../widgets/medication/medication_regimen_tile.dart';
import '../../widgets/medication/medication_summary_card.dart';
import 'add_medication_screen.dart';

/// Medications Tracking screen (Figma `10 · Medication`, node `52:239`).
///
/// Displays the weekly adherence pill and hero card, interactive "Today's
/// schedule" list, "My medications" regimen list with a detail/delete sheet,
/// loading/error/empty states, pull-to-refresh, and "+ Add medication"
/// navigation to [AddMedicationScreen].
class MedicationScreen extends StatefulWidget {
  const MedicationScreen({
    super.key,
    this.clock,
  });

  /// Optional clock override for deterministic future-dose testing.
  final DateTime Function()? clock;

  @override
  State<MedicationScreen> createState() => _MedicationScreenState();
}

class _MedicationScreenState extends State<MedicationScreen> {
  static const String _notDueYetMessage = "This dose isn't due yet.";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MedicationProvider>().loadToday();
    });
  }

  DateTime _now(MedicationProvider provider) =>
      (widget.clock?.call() ?? provider.now()).toLocal();

  static bool _isUntimedDose(
    MedicationDose dose,
    List<Medication> medications,
  ) {
    for (final med in medications) {
      if (med.id == dose.medicationId) {
        return med.times.isEmpty;
      }
    }
    return false;
  }

  static bool _isFuturePendingDose(
    MedicationDose dose,
    List<Medication> medications,
    DateTime nowLocal,
  ) {
    if (dose.isTaken) return false;
    if (_isUntimedDose(dose, medications)) return false;
    return dose.scheduledAt.toLocal().isAfter(nowLocal);
  }

  static String _mapToggleError(String? raw) {
    if (raw == null || raw.trim().isEmpty) {
      return 'Unable to update dose. Please try again.';
    }
    final lower = raw.toLowerCase();
    if (lower.contains("isn't due yet") ||
        lower.contains('not due yet') ||
        lower.contains('future')) {
      return _notDueYetMessage;
    }
    return raw;
  }

  Future<void> _onToggleDose(BuildContext context, MedicationDose dose) async {
    final provider = context.read<MedicationProvider>();
    if (provider.isSaving) return;

    if (_isFuturePendingDose(dose, provider.medications, _now(provider))) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(_notDueYetMessage),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    final ok = await provider.toggleDoseTaken(dose.id);
    if (!context.mounted || ok) return;

    final message = _mapToggleError(provider.errorMessage);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _openAddMedication(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddMedicationScreen(),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<MedicationProvider>().loadToday(refresh: true);
    }
  }

  Future<void> _openEditMedication(
    BuildContext context,
    Medication medication,
  ) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddMedicationScreen(existingMedication: medication),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<MedicationProvider>().loadToday(refresh: true);
    }
  }

  static String _formatRegimenTimes(List<String> times) {
    if (times.isEmpty) return 'Not set';
    return times.map((raw) {
      final trimmed = raw.trim();
      final upper = trimmed.toUpperCase();
      if (upper.endsWith('AM') || upper.endsWith('PM')) return trimmed;
      final parts = trimmed.split(':');
      if (parts.length != 2) return trimmed;
      final hour = int.tryParse(parts[0]);
      final minute = int.tryParse(parts[1]);
      if (hour == null || minute == null) return trimmed;
      final hour12 = hour % 12 == 0 ? 12 : hour % 12;
      final minStr = minute.toString().padLeft(2, '0');
      final period = hour >= 12 ? 'PM' : 'AM';
      return '$hour12:$minStr $period';
    }).join(', ');
  }

  void _showRegimenDetailSheet(BuildContext context, Medication medication) {
    final colors = context.appColors;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.bgSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        final isSaving = sheetContext.select<MedicationProvider, bool>(
          (p) => p.isSaving,
        );

        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: AppSpacing.xxxl,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: colors.borderDefault,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: colors.bgPrimarySubtle,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Icon(
                        Icons.medication_outlined,
                        color: colors.textBrand,
                        size: 22,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            medication.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.h3.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.xxs / 2),
                          Text(
                            '${medication.dosage} · ${medication.form}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.captionDefault.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                    vertical: AppSpacing.xs,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bgSurfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: colors.borderSubtle),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _DetailRow(
                        label: 'Frequency',
                        value: medication.frequency,
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      _DetailRow(
                        label: 'Scheduled times',
                        value: _formatRegimenTimes(medication.times),
                      ),
                      Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      _DetailRow(
                        label: 'Reminders',
                        value: medication.remindersEnabled ? 'On' : 'Off',
                      ),
                      if (medication.notes != null &&
                          medication.notes!.trim().isNotEmpty) ...[
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                        _DetailRow(
                          label: 'Notes',
                          value: medication.notes!,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                SizedBox(
                  height: 48,
                  child: TextButton.icon(
                    key: const Key('medication_edit_button'),
                    onPressed: isSaving
                        ? null
                        : () {
                            Navigator.of(sheetContext).pop();
                            _openEditMedication(context, medication);
                          },
                    style: TextButton.styleFrom(
                      backgroundColor: colors.bgPrimarySubtle,
                      foregroundColor: colors.textBrand,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    icon: const Icon(Icons.edit_outlined, size: 20),
                    label: Text(
                      'Edit medication',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textBrand,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                SizedBox(
                  height: 48,
                  child: TextButton.icon(
                    key: const Key('medication_delete_button'),
                    onPressed: isSaving
                        ? null
                        : () => _confirmAndDeleteMedication(
                              context,
                              sheetContext,
                              medication,
                            ),
                    style: TextButton.styleFrom(
                      backgroundColor: colors.dangerSubtle,
                      foregroundColor: colors.dangerText,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                    ),
                    icon: const Icon(Icons.delete_outline_rounded, size: 20),
                    label: Text(
                      'Delete medication',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.dangerText,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _confirmAndDeleteMedication(
    BuildContext screenContext,
    BuildContext sheetContext,
    Medication medication,
  ) async {
    final colors = sheetContext.appColors;
    final confirmed = await showDialog<bool>(
      context: sheetContext,
      builder: (dialogContext) => AlertDialog(
        backgroundColor: colors.bgSurface,
        title: Text(
          'Delete ${medication.name}?',
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
        ),
        content: Text(
          'This will remove ${medication.name} and its scheduled doses.',
          style: AppTextStyles.bodyDefault.copyWith(
            color: colors.textSecondary,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: Text(
              'Cancel',
              style: AppTextStyles.labelStrong.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          TextButton(
            key: const Key('medication_confirm_delete_button'),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: Text(
              'Delete',
              style: AppTextStyles.labelStrong.copyWith(
                color: colors.dangerText,
              ),
            ),
          ),
        ],
      ),
    );

    if (confirmed != true || !screenContext.mounted) return;

    final provider = screenContext.read<MedicationProvider>();
    final ok = await provider.deleteMedication(medication.id);

    if (ok) {
      if (sheetContext.mounted) {
        Navigator.of(sheetContext).pop();
      }
      if (screenContext.mounted) {
        ScaffoldMessenger.of(screenContext)
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('${medication.name} deleted'),
              behavior: SnackBarBehavior.floating,
            ),
          );
      }
    } else if (screenContext.mounted) {
      final message = provider.errorMessage ??
          'Unable to delete medication. Please try again.';
      ScaffoldMessenger.of(screenContext)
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
    final provider = context.watch<MedicationProvider>();

    final showInitialLoading =
        provider.isLoading && !provider.hasLoaded && provider.isEmpty;
    final showError = provider.errorMessage != null && provider.isEmpty;
    final showEmpty = !showInitialLoading && !showError && provider.isEmpty;
    final showPopulated = !showInitialLoading && !showError && !showEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !showPopulated,
        child: Column(
          children: [
            _MedicationAppBar(
              weeklyAdherencePercent: provider.summary.weeklyTotal > 0
                  ? provider.summary.weeklyAdherencePercent
                  : null,
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                showInitialLoading: showInitialLoading,
                showError: showError,
                showEmpty: showEmpty,
              ),
            ),
            if (showPopulated)
              _StickyAddMedicationBar(
                onAddPressed: () => _openAddMedication(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required MedicationProvider provider,
    required bool showInitialLoading,
    required bool showError,
    required bool showEmpty,
  }) {
    final colors = context.appColors;

    if (showInitialLoading) {
      return const SkeletonLoader(
        itemCount: 4,
        padding: EdgeInsets.all(AppSpacing.lg),
      );
    }

    if (showError) {
      return ErrorState(
        message: provider.errorMessage!,
        onRetry: () =>
            context.read<MedicationProvider>().loadToday(refresh: true),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.medication_outlined,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'No medications yet',
        message:
            'Add your daily medications to keep track of scheduled doses.',
        buttonLabel: '+ Add medication',
        onPressed: () => _openAddMedication(context),
      );
    }

    final doses = provider.todayDoses;
    final medications = provider.medications;
    final summary = provider.summary;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<MedicationProvider>().loadToday(refresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MedicationSummaryCard(summary: summary),
            const SizedBox(height: AppSpacing.lg),

            // ── Today's Schedule Header ─────────────────────────────────────
            Text(
              "Today's schedule",
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── Grouped Today's Schedule Card ───────────────────────────────
            Container(
              key: const Key('medication_today_schedule_card'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xxs,
              ),
              decoration: BoxDecoration(
                color: colors.bgSurface,
                borderRadius: BorderRadius.circular(AppRadius.xl),
                border: Border.all(color: colors.borderSubtle),
                boxShadow: [
                  BoxShadow(
                    color: colors.textPrimary.withValues(alpha: 0.05),
                    blurRadius: AppSpacing.md,
                    offset: const Offset(0, AppSpacing.xxs),
                  ),
                ],
              ),
              child: doses.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                      ),
                      child: Text(
                        'No doses scheduled for today.',
                        textAlign: TextAlign.center,
                        style: AppTextStyles.bodyDefault.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    )
                  : ListView.separated(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: doses.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        thickness: 1,
                        color: colors.borderSubtle,
                      ),
                      itemBuilder: (context, index) {
                        final dose = doses[index];
                        final nowLocal = _now(provider);
                        final isUntimed = _isUntimedDose(dose, medications);
                        final isFuture = _isFuturePendingDose(
                          dose,
                          medications,
                          nowLocal,
                        );
                        return MedicationDoseTile(
                          dose: dose,
                          enabled: !provider.isSaving,
                          isFuture: isFuture,
                          isUntimed: isUntimed,
                          onToggle: () => _onToggleDose(context, dose),
                        );
                      },
                    ),
            ),

            // ── My Medications Section ──────────────────────────────────────
            if (medications.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.lg),
              Text(
                'My medications',
                style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.sm),
              Container(
                key: const Key('medication_my_medications_card'),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.xxs,
                ),
                decoration: BoxDecoration(
                  color: colors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  border: Border.all(color: colors.borderSubtle),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.05),
                      blurRadius: AppSpacing.md,
                      offset: const Offset(0, AppSpacing.xxs),
                    ),
                  ],
                ),
                child: ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: medications.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.borderSubtle,
                  ),
                  itemBuilder: (context, index) {
                    final med = medications[index];
                    return MedicationRegimenTile(
                      medication: med,
                      onTap: () => _showRegimenDetailSheet(context, med),
                      onDelete: () => confirmAndDeleteMedication(context, med),
                    );
                  },
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textSecondary,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: AppTextStyles.captionStrong.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MedicationAppBar extends StatelessWidget {
  const _MedicationAppBar({
    required this.weeklyAdherencePercent,
    required this.onBack,
  });

  final int? weeklyAdherencePercent;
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
              key: const Key('medication_back_button'),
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
              'Medications',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          if (weeklyAdherencePercent != null)
            StatusPill(
              key: const Key('medication_weekly_pill'),
              label: '$weeklyAdherencePercent% this week',
              type: StatusPillType.success,
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.sm,
                vertical: AppSpacing.xs - 1,
              ),
            )
          else
            const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _StickyAddMedicationBar extends StatelessWidget {
  const _StickyAddMedicationBar({required this.onAddPressed});

  final VoidCallback onAddPressed;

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
            key: const Key('medication_add_button'),
            text: '+ Add medication',
            onPressed: onAddPressed,
          ),
        ),
      ),
    );
  }
}
