import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_model.dart';
import '../../providers/water_provider.dart';

/// Prompts the user to confirm deleting [log], invokes
/// [WaterProvider.deleteWater], and surfaces any failure in a SnackBar.
Future<void> confirmAndDeleteWaterEntry(
  BuildContext context,
  WaterLog log,
) async {
  final provider = context.read<WaterProvider>();
  if (provider.isSaving) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete entry?',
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
          key: const Key('water_cancel_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TextButton(
          key: const Key('water_confirm_delete_button'),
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

  final ok = await provider.deleteWater(log.id);
  if (!ok && context.mounted) {
    final message =
        provider.errorMessage ?? 'Unable to delete entry. Please try again.';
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

/// Reusable row displaying a single [WaterLog] entry inside the grouped
/// "Today's intake" card (Figma `09 · Water Intake`, node `52:201`).
class WaterLogTile extends StatelessWidget {
  const WaterLogTile({
    super.key,
    required this.log,
    this.onTap,
    this.onDelete,
  });

  final WaterLog log;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  /// Formats [timestamp] as local clock time (e.g. `10:15 AM`).
  static String formatClockTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.infoSubtle,
              borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            ),
            child: Icon(
              Icons.water_drop_outlined,
              color: colors.infoFill,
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
                  '+${log.amountMl} mL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  'Water',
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
          Text(
            formatClockTime(log.recordedAt),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.captionStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
          if (onDelete != null) ...[
            const SizedBox(width: AppSpacing.xxs),
            IconButton(
              key: Key('water_delete_button_${log.id}'),
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: colors.textTertiary,
              ),
              tooltip: 'Delete entry',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: 36,
                minHeight: 36,
              ),
              splashRadius: 20,
            ),
          ],
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: content,
    );
  }
}
