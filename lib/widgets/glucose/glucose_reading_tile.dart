import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';

/// Reusable list row displaying a single [GlucoseLog] entry.
///
/// Matches the grouped "Recent readings" row design in Figma `06 · Glucose Tracking`:
/// flat semantic status dot, glucose value + `mg/dL` unit, reading context
/// subtitle, and trailing relative timestamp.
class GlucoseReadingTile extends StatelessWidget {
  const GlucoseReadingTile({
    super.key,
    required this.reading,
    this.unit = 'mg/dL',
    this.onTap,
  });

  final GlucoseLog reading;
  final String unit;
  final VoidCallback? onTap;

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
