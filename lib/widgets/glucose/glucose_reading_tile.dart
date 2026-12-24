import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';
import '../../providers/glucose_provider.dart';

/// Prompts the user to confirm deleting [reading], invokes
/// [GlucoseProvider.deleteReading], and surfaces any failure in a SnackBar.
Future<void> confirmAndDeleteGlucoseReading(
  BuildContext context,
  GlucoseLog reading,
) async {
  final provider = context.read<GlucoseProvider>();
  if (provider.isSaving) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete reading?',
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
          key: const Key('glucose_cancel_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TextButton(
          key: const Key('glucose_confirm_delete_button'),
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

  final ok = await provider.deleteReading(reading.id);
  if (!ok && context.mounted) {
    final message = provider.errorMessage ??
        'Unable to delete reading. Please try again.';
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

/// Reusable list row displaying a single [GlucoseLog] entry.
///
/// Matches the grouped "Recent readings" row design in Figma `06 · Glucose Tracking`:
/// flat semantic status dot, glucose value + `mg/dL` unit, reading context
/// subtitle, trailing relative timestamp, and an optional delete icon button.
class GlucoseReadingTile extends StatelessWidget {
  const GlucoseReadingTile({
    super.key,
    required this.reading,
    this.unit = 'mg/dL',
    this.onTap,
    this.onDelete,
  });

  final GlucoseLog reading;
  final String unit;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

  String _formatValue(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  Color _dotColor(AppThemeColors colors, String status) {
    final normalized = status.trim().toLowerCase();
    if (normalized.contains('low')) {
      return colors.dangerFill;
    }
    if (normalized.contains('high') || normalized.contains('elevated')) {
      return colors.warningFill;
    }
    return colors.successFill;
  }

  /// Formats [timestamp] relative to today:
  /// - Today → clock time (e.g. `8:30 AM`)
  /// - Yesterday → `Yesterday`
  /// - Older → short date (e.g. `Nov 28`)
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
    final dotColor = _dotColor(colors, reading.status);
    final timeLabel = formatRelativeTime(reading.recordedAt);

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: dotColor,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.baseline,
                  textBaseline: TextBaseline.alphabetic,
                  children: [
                    Text(
                      _formatValue(reading.glucoseValue),
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs + 1),
                    Text(
                      unit,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  reading.measurementType,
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
            timeLabel,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.captionStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
          if (onDelete != null) ...[
            const SizedBox(width: AppSpacing.xxs),
            IconButton(
              key: Key('glucose_delete_button_${reading.id}'),
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: colors.textTertiary,
              ),
              tooltip: 'Delete reading',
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
