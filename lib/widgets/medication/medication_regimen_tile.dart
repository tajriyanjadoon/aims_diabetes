import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/medication_model.dart';
import '../../providers/medication_provider.dart';

/// Prompts the user to confirm deleting [medication], invokes
/// [MedicationProvider.deleteMedication], and surfaces any failure in a
/// floating SnackBar.
Future<void> confirmAndDeleteMedication(
  BuildContext context,
  Medication medication,
) async {
  final provider = context.read<MedicationProvider>();
  if (provider.isSaving) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete medication?',
        style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
      ),
      content: Text(
        "This can't be undone.",
        style: AppTextStyles.bodyDefault.copyWith(
          color: colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          key: const Key('medication_cancel_delete_button'),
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

  if (confirmed != true || !context.mounted) return;
  if (provider.isSaving) return;

  final ok = await provider.deleteMedication(medication.id);
  if (!ok && context.mounted) {
    final message = provider.errorMessage ??
        'Unable to delete medication. Please try again.';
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

/// Presentational list row displaying an active [Medication] regimen inside
/// the grouped "My medications" card (Figma `10 · Medication`,
/// nodes `52:301`–`52:318`).
class MedicationRegimenTile extends StatelessWidget {
  const MedicationRegimenTile({
    super.key,
    required this.medication,
    this.onTap,
    this.onDelete,
  });

  final Medication medication;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      key: Key('medication_regimen_tile_${medication.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: colors.bgPrimarySubtle,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(
                Icons.medication_outlined,
                color: colors.textBrand,
                size: 20,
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
                    style: AppTextStyles.labelStrong.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs / 2),
                  Text(
                    '${medication.dosage} · ${medication.frequency}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionDefault.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            if (onDelete != null) ...[
              const SizedBox(width: AppSpacing.xxs),
              IconButton(
                key: Key('medication_delete_button_${medication.id}'),
                onPressed: onDelete,
                icon: Icon(
                  Icons.delete_outline_rounded,
                  size: 19,
                  color: colors.textTertiary,
                ),
                tooltip: 'Delete medication',
                visualDensity: VisualDensity.compact,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(
                  minWidth: 36,
                  minHeight: 36,
                ),
                splashRadius: 20,
              ),
            ],
            const SizedBox(width: AppSpacing.xs),
            Icon(
              Icons.chevron_right_rounded,
              color: colors.textTertiary,
              size: 20,
            ),
          ],
        ),
      ),
    );
  }
}
