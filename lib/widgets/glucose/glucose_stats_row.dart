import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';

/// Row of 3 equal-width glucose summary stat tiles matching Figma
/// `06 · Glucose Tracking` (node `51:191`):
/// - Average (mg/dL)
/// - In range (%) — value tinted in semantic success green
/// - Readings (/day)
class GlucoseStatsRow extends StatelessWidget {
  const GlucoseStatsRow({
    super.key,
    required this.summary,
  });

  final GlucoseSummary summary;

  String _formatReadingsPerDay(double value) {
    final rounded = double.parse(value.toStringAsFixed(1));
    if (rounded == rounded.roundToDouble()) {
      return rounded.toInt().toString();
    }
    return rounded.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      key: const Key('glucose_stats_row'),
      children: [
        Expanded(
          child: _StatTile(
            value: summary.averageGlucose.round().toString(),
            valueColor: colors.textPrimary,
            label: 'Average',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatTile(
            value: summary.timeInRangePercent.round().toString(),
            suffix: '%',
            valueColor: colors.successText,
            label: 'In range',
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _StatTile(
            value: _formatReadingsPerDay(summary.readingsPerDay),
            suffix: '/day',
            valueColor: colors.textPrimary,
            label: 'Readings',
          ),
        ),
      ],
    );
  }
}

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.value,
    this.suffix,
    required this.valueColor,
    required this.label,
  });

  final String value;
  final String? suffix;
  final Color valueColor;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: AlignmentDirectional.centerStart,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: AppTextStyles.h2.copyWith(color: valueColor),
                ),
                if (suffix != null) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    suffix!,
                    style: AppTextStyles.captionStrong.copyWith(
                      color: colors.textSecondary,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textTertiary,
            ),
          ),
        ],
      ),
    );
  }
}
