import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/meal_model.dart';

/// Hero "Today's nutrition" summary card matching Figma `07 · Meal Tracking`
/// (node `51:267`).
///
/// Displays today's computed total calories and 3 macro progress bars
/// (`Carbs`, `Protein`, `Fat`) against fixed daily targets — plain sums only,
/// no medical or nutrition advice.
class MealNutritionCard extends StatelessWidget {
  const MealNutritionCard({
    super.key,
    required this.summary,
  });

  final MealDailySummary summary;

  static String formatCalories(int calories) {
    final s = calories.toString();
    if (s.length <= 3) return s;
    final buffer = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      final remaining = s.length - i;
      if (i > 0 && remaining % 3 == 0) {
        buffer.write(',');
      }
      buffer.write(s[i]);
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('meal_nutrition_card'),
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
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      "Today's nutrition",
                      style: AppTextStyles.titleCard.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xxs / 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: AlignmentDirectional.centerStart,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            formatCalories(summary.totalCalories),
                            style: AppTextStyles.h1.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.xxs + 1),
                          Text(
                            'kcal',
                            style: AppTextStyles.bodyMedium.copyWith(
                              color: colors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: colors.warningSubtle,
                  borderRadius: BorderRadius.circular(AppRadius.sm + 2),
                ),
                child: Icon(
                  Icons.restaurant_outlined,
                  color: colors.warningFill,
                  size: 24,
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          _MacroProgressRow(
            key: const Key('meal_macro_carbs'),
            label: 'Carbs',
            valueG: summary.totalCarbsG,
            goalG: summary.carbsGoalG,
            progress: summary.carbsProgress,
            barColor: colors.warningFill,
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          _MacroProgressRow(
            key: const Key('meal_macro_protein'),
            label: 'Protein',
            valueG: summary.totalProteinG,
            goalG: summary.proteinGoalG,
            progress: summary.proteinProgress,
            barColor: colors.successFill,
          ),
          const SizedBox(height: AppSpacing.sm + 2),
          _MacroProgressRow(
            key: const Key('meal_macro_fat'),
            label: 'Fat',
            valueG: summary.totalFatG,
            goalG: summary.fatGoalG,
            progress: summary.fatProgress,
            barColor: colors.infoFill,
          ),
        ],
      ),
    );
  }
}

class _MacroProgressRow extends StatelessWidget {
  const _MacroProgressRow({
    super.key,
    required this.label,
    required this.valueG,
    required this.goalG,
    required this.progress,
    required this.barColor,
  });

  final String label;
  final int valueG;
  final int goalG;
  final double progress;
  final Color barColor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final clamped = progress.clamp(0.0, 1.0);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              label,
              style: AppTextStyles.captionStrong.copyWith(
                color: colors.textSecondary,
              ),
            ),
            Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '$valueG g',
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xxs),
                Text(
                  '/ $goalG g',
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.xs - 1),
        ClipRRect(
          borderRadius: BorderRadius.circular(AppRadius.full),
          child: Container(
            height: AppSpacing.xs - 1,
            width: double.infinity,
            color: colors.bgSurfaceAlt,
            alignment: Alignment.centerLeft,
            child: FractionallySizedBox(
              widthFactor: clamped,
              child: Container(
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: BorderRadius.circular(AppRadius.full),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
