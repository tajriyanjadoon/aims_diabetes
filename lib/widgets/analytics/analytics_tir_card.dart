import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/analytics_model.dart';

/// "Time in range" proportional 3-segment bar & legend card matching Figma
/// `13 · Analytics & Reports` (`53:311`–`53:326`).
///
/// Sizes the Low (`warningFill`), In range (`successFill`), and High
/// (`dangerFill`) segments proportionally to their integer percentages (omitting
/// `0%` segments) so the bar visually matches the legend.
class AnalyticsTirCard extends StatelessWidget {
  const AnalyticsTirCard({
    super.key,
    required this.summary,
  });

  final AnalyticsSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final segments = <(String key, int percent, Color color)>[
      if (summary.lowPercent > 0)
        ('low', summary.lowPercent, colors.warningFill),
      if (summary.timeInRangePercent > 0)
        ('in_range', summary.timeInRangePercent, colors.successFill),
      if (summary.highPercent > 0)
        ('high', summary.highPercent, colors.dangerFill),
    ];

    return Container(
      key: const Key('analytics_tir_card'),
      padding: const EdgeInsets.all(AppSpacing.md),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            'Time in range',
            style: AppTextStyles.titleCard.copyWith(color: colors.textPrimary),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (segments.isNotEmpty)
            Row(
              key: const Key('analytics_tir_bar'),
              children: [
                for (var i = 0; i < segments.length; i++) ...[
                  if (i > 0) const SizedBox(width: 3),
                  Expanded(
                    key: Key('analytics_tir_segment_${segments[i].$1}'),
                    flex: segments[i].$2,
                    child: Container(
                      height: 14,
                      decoration: BoxDecoration(
                        color: segments[i].$3,
                        borderRadius: BorderRadius.circular(AppSpacing.xxs),
                      ),
                    ),
                  ),
                ],
              ],
            )
          else
            Container(
              key: const Key('analytics_tir_bar_empty'),
              height: 14,
              decoration: BoxDecoration(
                color: colors.bgSurfaceAlt,
                borderRadius: BorderRadius.circular(AppSpacing.xxs),
              ),
            ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            key: const Key('analytics_tir_legend'),
            spacing: AppSpacing.md,
            runSpacing: AppSpacing.xs,
            children: [
              _LegendItem(
                color: colors.warningFill,
                label: 'Low ${summary.lowPercent}%',
              ),
              _LegendItem(
                color: colors.successFill,
                label: 'In range ${summary.timeInRangePercent}%',
              ),
              _LegendItem(
                color: colors.dangerFill,
                label: 'High ${summary.highPercent}%',
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _LegendItem extends StatelessWidget {
  const _LegendItem({
    required this.color,
    required this.label,
  });

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTextStyles.captionDefault.copyWith(
            color: colors.textSecondary,
          ),
        ),
      ],
    );
  }
}
