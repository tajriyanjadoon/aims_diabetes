import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';

/// "This week" 7-day active-minutes bar chart card matching Figma
/// `08 · Exercise Tracking` (node `51:375`).
///
/// Built with plain Flutter layout widgets (zero external packages):
/// - Today's bar (`isToday`) is highlighted in `bgPrimary`.
/// - Rest days (`totalMinutes == 0`) render as a 6px `bgPrimarySubtle` stub.
/// - Other active days render in `borderDefault` scaled proportionally to the
///   week's peak minutes.
class ExerciseWeeklyChart extends StatelessWidget {
  const ExerciseWeeklyChart({
    super.key,
    required this.weeklySeries,
  });

  final List<ExerciseDailyPoint> weeklySeries;

  static const double _maxBarHeight = 92.0;
  static const double _minActiveBarHeight = 14.0;
  static const double _restStubHeight = 6.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final maxMinutes = weeklySeries.isEmpty
        ? 0
        : weeklySeries
            .map((p) => p.totalMinutes)
            .reduce(math.max);

    return Container(
      key: const Key('exercise_weekly_chart_card'),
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
            'This week',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.titleCard.copyWith(
              color: colors.textPrimary,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          if (weeklySeries.isNotEmpty)
            Row(
              key: const Key('exercise_weekly_bars_row'),
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final point in weeklySeries)
                  Expanded(
                    child: _DayBarColumn(
                      point: point,
                      maxMinutes: maxMinutes,
                      maxBarHeight: _maxBarHeight,
                      minActiveBarHeight: _minActiveBarHeight,
                      restStubHeight: _restStubHeight,
                    ),
                  ),
              ],
            ),
        ],
      ),
    );
  }
}

class _DayBarColumn extends StatelessWidget {
  const _DayBarColumn({
    required this.point,
    required this.maxMinutes,
    required this.maxBarHeight,
    required this.minActiveBarHeight,
    required this.restStubHeight,
  });

  final ExerciseDailyPoint point;
  final int maxMinutes;
  final double maxBarHeight;
  final double minActiveBarHeight;
  final double restStubHeight;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isRestDay = point.totalMinutes <= 0 || maxMinutes <= 0;

    final double barHeight = isRestDay
        ? restStubHeight
        : ((point.totalMinutes / maxMinutes) * maxBarHeight)
            .clamp(minActiveBarHeight, maxBarHeight);

    final Color barColor = isRestDay
        ? colors.bgPrimarySubtle
        : (point.isToday ? colors.bgPrimary : colors.borderDefault);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: maxBarHeight,
          child: Align(
            alignment: Alignment.bottomCenter,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOut,
              width: AppSpacing.lg,
              height: barHeight,
              decoration: BoxDecoration(
                color: barColor,
                borderRadius: BorderRadius.circular(AppRadius.xs - 1),
              ),
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Text(
          point.dayLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: AppTextStyles.captionDefault.copyWith(
            color: point.isToday ? colors.textBrand : colors.textTertiary,
            fontWeight: point.isToday ? FontWeight.w600 : FontWeight.w400,
          ),
        ),
      ],
    );
  }
}
