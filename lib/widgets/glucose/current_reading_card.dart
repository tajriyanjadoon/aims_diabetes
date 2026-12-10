import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';

/// Hero card showing the user's latest blood glucose reading on `GlucoseScreen`
/// (Figma `06 · Glucose Tracking`, node `51:149`).
///
/// Uses a flat semantic status indicator (dot + label, no background box)
/// matching the Home Dashboard `GlucoseCard` style, followed by the display
/// glucose value and the informational target-range footer.
class CurrentReadingCard extends StatelessWidget {
  const CurrentReadingCard({
    super.key,
    required this.reading,
    this.targetMin = GlucoseTargetRange.defaultMin,
    this.targetMax = GlucoseTargetRange.defaultMax,
    this.unit = 'mg/dL',
  });

  final GlucoseLog reading;
  final double targetMin;
  final double targetMax;
  final String unit;

  String _formatNumber(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  Color _statusColor(AppThemeColors colors, String status) {
    final normalized = status.trim().toLowerCase();
    if (normalized.contains('low')) {
      return colors.dangerText;
    }
    if (normalized.contains('high') || normalized.contains('elevated')) {
      return colors.warningText;
    }
    return colors.successText;
  }

  String _formatSubtitleTimestamp(DateTime timestamp) {
    final local = timestamp.toLocal();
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
      _ => '${months[local.month - 1]} ${local.day}',
    };

    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';

    return '$dayLabel, $hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final statusColor = _statusColor(colors, reading.status);
    final subtitle =
        '${reading.measurementType} · ${_formatSubtitleTimestamp(reading.recordedAt)}';

    return Container(
      key: const Key('glucose_current_reading_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: AppSpacing.xl,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // ── Top Row: Droplet Icon Chip + Title/Subtitle + Flat Status ─────
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: AppSpacing.xxxl,
                height: AppSpacing.xxxl,
                decoration: BoxDecoration(
                  color: colors.bgPrimarySubtle,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  Icons.water_drop_outlined,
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
                      'Current reading',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.titleCard.copyWith(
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
              const SizedBox(width: AppSpacing.xs),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: AppSpacing.xs,
                    height: AppSpacing.xs,
                    decoration: BoxDecoration(
                      color: statusColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs + 2),
                  Text(
                    reading.status,
                    style: AppTextStyles.captionStrong.copyWith(
                      color: statusColor,
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.md),

          // ── Display Value + Unit ──────────────────────────────────────────
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                _formatNumber(reading.glucoseValue),
                style: AppTextStyles.displayNumber.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                unit,
                style: AppTextStyles.bodyMedium.copyWith(
                  color: colors.textSecondary,
                ),
              ),
            ],
          ),

          const SizedBox(height: AppSpacing.sm),

          // ── Target Range Footer ───────────────────────────────────────────
          Row(
            children: [
              Container(
                width: AppSpacing.xs - 2,
                height: AppSpacing.xs - 2,
                decoration: BoxDecoration(
                  color: colors.successFill,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Expanded(
                child: Text(
                  'Target range ${_formatNumber(targetMin)}–${_formatNumber(targetMax)} $unit',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
