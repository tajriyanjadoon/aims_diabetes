import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';
import '../../providers/exercise_provider.dart';

/// Prompts the user to confirm deleting [log], invokes
/// [ExerciseProvider.deleteWorkout], and surfaces any failure in a SnackBar.
Future<void> confirmAndDeleteExerciseEntry(
  BuildContext context,
  ExerciseLog log,
) async {
  final provider = context.read<ExerciseProvider>();
  if (provider.isSaving) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete workout?',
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
          key: const Key('exercise_cancel_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TextButton(
          key: const Key('exercise_confirm_delete_button'),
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

  final ok = await provider.deleteWorkout(log.id);
  if (!ok && context.mounted) {
    final message =
        provider.errorMessage ?? 'Unable to delete workout. Please try again.';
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

/// Reusable list row displaying a single [ExerciseLog] inside the grouped
/// "Today's activity" card (Figma `08 · Exercise Tracking`, node `51:403`).
class ExerciseLogTile extends StatelessWidget {
  const ExerciseLogTile({
    super.key,
    required this.log,
    this.onTap,
    this.onDelete,
  });

  final ExerciseLog log;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  static IconData iconForActivity(String activity) {
    final normalized = activity.trim().toLowerCase();
    if (normalized.contains('walk')) return Icons.directions_walk_rounded;
    if (normalized.contains('run') || normalized.contains('jog')) {
      return Icons.directions_run_rounded;
    }
    if (normalized.contains('cycl') || normalized.contains('bike')) {
      return Icons.directions_bike_rounded;
    }
    if (normalized.contains('yoga') || normalized.contains('stretch')) {
      return Icons.self_improvement_rounded;
    }
    if (normalized.contains('gym') ||
        normalized.contains('weight') ||
        normalized.contains('strength')) {
      return Icons.fitness_center_rounded;
    }
    if (normalized.contains('swim')) return Icons.pool_rounded;
    return Icons.monitor_heart_outlined;
  }

  (Color bg, Color fg) _chipColors(AppThemeColors colors, String activity) {
    final normalized = activity.trim().toLowerCase();
    if (normalized.contains('walk')) {
      return (colors.successSubtle, colors.successFill);
    }
    if (normalized.contains('run') || normalized.contains('jog')) {
      return (colors.warningSubtle, colors.warningFill);
    }
    if (normalized.contains('cycl') ||
        normalized.contains('bike') ||
        normalized.contains('swim')) {
      return (colors.infoSubtle, colors.infoFill);
    }
    if (normalized.contains('yoga') || normalized.contains('stretch')) {
      return (colors.bgPrimarySubtle, colors.textBrand);
    }
    if (normalized.contains('gym') || normalized.contains('strength')) {
      return (colors.dangerSubtle, colors.dangerFill);
    }
    return (colors.successSubtle, colors.successFill);
  }

  /// Formats [timestamp] relative to today:
  /// - Today → clock time (e.g. `7:00 AM`)
  /// - Yesterday → `Yesterday`
  /// - Older → short date (e.g. `Nov 29`)
  static String formatRelativeTime(DateTime timestamp, {DateTime? now}) {
    final local = timestamp.toLocal();
    final ref = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ref.year, ref.month, ref.day);
    final date = DateTime(local.year, local.month, local.day);
    final diffDays = today.difference(date).inDays;

    if (diffDays == 0) {
      final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      final period = local.hour >= 12 ? 'PM' : 'AM';
      return '$hour12:$minute $period';
    }
    if (diffDays == 1) {
      return 'Yesterday';
    }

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
    return '${months[local.month - 1]} ${local.day}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (chipBg, chipFg) = _chipColors(colors, log.activity);

    final content = Padding(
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
              iconForActivity(log.activity),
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
                  log.activity,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  log.intensity,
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
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '${log.durationMin} min',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.labelStrong.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs / 2),
              Text(
                formatRelativeTime(log.performedAt),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.captionDefault.copyWith(
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
          if (onDelete != null) ...[
            const SizedBox(width: AppSpacing.xxs),
            IconButton(
              key: Key('exercise_delete_button_${log.id}'),
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: colors.textTertiary,
              ),
              tooltip: 'Delete workout',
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
