import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/analytics_model.dart';

/// 2×2 KPI metric grid for Figma `13 · Analytics & Reports` (`53:275`–`53:297`).
///
/// Displays Avg glucose (mg/dL), Time in range (%, value in `successText`),
/// Avg carbs/day (g), and Active days (days) using theme tokens only.
class AnalyticsMetricGrid extends StatelessWidget {
  const AnalyticsMetricGrid({
    super.key,
    required this.summary,
  });

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      key: const Key('analytics_metric_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                key: const Key('analytics_metric_avg_glucose'),
                value: '${summary.averageGlucose.round()}',
                unit: 'mg/dL',
                label: 'Avg glucose',
                valueColor: colors.textPrimary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                key: const Key('analytics_metric_tir'),
                value: '${summary.timeInRangePercent}',
                unit: '%',
                label: 'Time in range',
                valueColor: colors.successText,
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _MetricTile(
                key: const Key('analytics_metric_avg_carbs'),
                value: '${summary.avgCarbsPerDay}',
                unit: 'g',
                label: 'Avg carbs/day',
                valueColor: colors.textPrimary,
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MetricTile(
                key: const Key('analytics_metric_active_days'),
                value: '${summary.activeDays}',
                unit: 'days',
                label: 'Active days',
                valueColor: colors.textPrimary,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MetricTile extends StatelessWidget {
  const _MetricTile({
    super.key,
    required this.value,
    required this.unit,
    required this.label,
    required this.valueColor,
  });

  final String value;
  final String unit;
  final String label;
  final Color valueColor;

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
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Text(
                value,
                style: AppTextStyles.h2.copyWith(color: valueColor),
              ),
              const SizedBox(width: 3),
              Flexible(
                child: Text(
                  unit,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionStrong.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ),
            ],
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
