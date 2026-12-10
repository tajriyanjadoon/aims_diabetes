import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';

/// Hero daily exercise summary card matching Figma `08 · Exercise Tracking`
/// (node `51:362`).
///
/// Displays the green activity icon chip, today's total active minutes, daily
/// goal & calories burned subtitle, and either a flat green "Done" indicator
/// (when [ExerciseSummary.goalMet] is `true`) or a compact progress percentage.
class ExerciseSummaryCard extends StatelessWidget {
  const ExerciseSummaryCard({
    super.key,
    required this.summary,
  });

  final ExerciseSummary summary;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final percent = (summary.progress * 100).round();

    return Container(
      key: const Key('exercise_summary_card'),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.successSubtle,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              Icons.monitor_heart_outlined,
              color: colors.successFill,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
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
                        '${summary.todayMinutes}',
                        style: AppTextStyles.displayNumber.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs + 1),
                      Text(
                        'min active',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  'Goal ${summary.dailyGoalMinutes} min · ${summary.todayCalories} kcal burned',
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
          if (summary.goalMet)
            Row(
              key: const Key('exercise_goal_done_indicator'),
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: AppSpacing.xs,
                  height: AppSpacing.xs,
                  decoration: BoxDecoration(
                    color: colors.successText,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs + 2),
                Text(
                  'Done',
                  style: AppTextStyles.captionStrong.copyWith(
                    color: colors.successText,
                  ),
                ),
              ],
            )
          else
            Text(
              '$percent%',
              key: const Key('exercise_goal_progress_label'),
              style: AppTextStyles.captionStrong.copyWith(
                color: colors.textBrand,
              ),
            ),
        ],
      ),
    );
  }
}
