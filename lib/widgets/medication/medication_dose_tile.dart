import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/medication_model.dart';

/// Presentational list row displaying a single scheduled [MedicationDose]
/// inside the grouped "Today's schedule" card (Figma `10 · Medication`,
/// nodes `52:269`–`52:298`).
///
/// - Taken: green icon chip (`successSubtle` / `successFill`) + filled green
///   check circle.
/// - Pending: brand-subtle icon chip (`bgPrimarySubtle` / `textBrand`) +
///   outlined empty circle.
/// - Tapping the row (or status circle) invokes [onToggle].
class MedicationDoseTile extends StatelessWidget {
  const MedicationDoseTile({
    super.key,
    required this.dose,
    this.onToggle,
    this.enabled = true,
    this.isFuture = false,
    this.isUntimed = false,
  });

  final MedicationDose dose;
  final VoidCallback? onToggle;
  final bool enabled;
  final bool isFuture;
  final bool isUntimed;

  /// Formats [timestamp] as a 12-hour local clock time (e.g. `8:00 AM`).
  static String formatScheduledTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isTaken = dose.isTaken;
    final isLockedFuture = isFuture && !isTaken;

    final chipBg = isTaken ? colors.successSubtle : colors.bgPrimarySubtle;
    final chipFg = isTaken ? colors.successFill : colors.textBrand;
    final timeLabel =
        isUntimed ? 'As needed' : formatScheduledTime(dose.scheduledAt);
    final subtitle = dose.dosage.isNotEmpty
        ? '${dose.dosage} · $timeLabel'
        : timeLabel;

    return InkWell(
      key: Key('medication_dose_tile_${dose.id}'),
      onTap: enabled ? onToggle : null,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: chipBg,
                borderRadius: BorderRadius.circular(AppRadius.sm + 1),
              ),
              child: Icon(
                Icons.medication_outlined,
                color: chipFg,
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
                    dose.medicationName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelStrong.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs / 2),
                  Text(
                    subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionDefault.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Semantics(
              checked: isTaken,
              button: true,
              enabled: enabled && !isLockedFuture,
              label: isTaken
                  ? '${dose.medicationName} taken'
                  : isLockedFuture
                      ? '${dose.medicationName} not due yet'
                      : 'Mark ${dose.medicationName} as taken',
              child: Opacity(
                opacity: isLockedFuture ? 0.45 : 1.0,
                child: AnimatedContainer(
                  key: Key('medication_dose_toggle_${dose.id}'),
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOut,
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: isTaken ? colors.successFill : colors.bgSurface,
                    shape: BoxShape.circle,
                    border: isTaken
                        ? null
                        : Border.all(
                            color: isLockedFuture
                                ? colors.borderSubtle
                                : colors.borderDefault,
                            width: 2,
                          ),
                  ),
                  alignment: Alignment.center,
                  child: isTaken
                      ? Icon(
                          Icons.check_rounded,
                          color: colors.textOnPrimary,
                          size: 16,
                        )
                      : null,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
