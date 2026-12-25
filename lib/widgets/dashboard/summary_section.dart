import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';
import '../../models/meal_model.dart';
import '../../models/medication_model.dart';
import '../../models/water_model.dart';
import '../../screens/exercise/exercise_screen.dart';
import '../../screens/meals/meal_screen.dart';
import '../../screens/medication/medication_screen.dart';
import '../../screens/water/water_screen.dart';

/// "Today's summary" dashboard section matching Figma node `9:28`, expanded
/// to a 2×2 grid of 4 provider-backed [SummaryStatTile] cards:
/// - Water: `WaterProvider` ([WaterDailySummary])
/// - Exercise: `ExerciseProvider` ([ExerciseSummary])
/// - Medication: `MedicationProvider` ([MedicationSummary])
/// - Meals: `MealProvider` ([MealDailySummary])
class SummarySection extends StatelessWidget {
  const SummarySection({
    super.key,
    required this.water,
    this.isWaterLoading = false,
    required this.exercise,
    this.isExerciseLoading = false,
    required this.medication,
    this.isMedicationLoading = false,
    this.meal = const MealDailySummary.empty(),
    this.isMealLoading = false,
    this.onAnalyticsTap,
  });

  final WaterDailySummary water;
  final bool isWaterLoading;
  final ExerciseSummary exercise;
  final bool isExerciseLoading;
  final MedicationSummary medication;
  final bool isMedicationLoading;
  final MealDailySummary meal;
  final bool isMealLoading;
  final VoidCallback? onAnalyticsTap;

  String _formatLiters(double value) {
    if (value == value.roundToDouble()) {
      return value.toInt().toString();
    }
    return value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      key: const Key('dashboard_summary_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Text(
                "Today's summary",
                style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
              ),
            ),
            if (onAnalyticsTap != null)
              InkWell(
                key: const Key('dashboard_analytics_link'),
                onTap: onAnalyticsTap,
                borderRadius: BorderRadius.circular(AppRadius.xs),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxs,
                    vertical: AppSpacing.xxs,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Analytics',
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textBrand,
                        ),
                      ),
                      const SizedBox(width: 2),
                      Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: colors.textBrand,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              // Opens the full Water Intake screen.
              child: GestureDetector(
                key: const Key('dashboard_water_tile'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const WaterScreen(),
                    ),
                  );
                },
                child: SummaryStatTile(
                  icon: Icons.water_drop_outlined,
                  iconColor: colors.infoFill,
                  progressColor: colors.infoFill,
                  value: isWaterLoading ? '--' : _formatLiters(water.totalLiters),
                  unit: '/ ${_formatLiters(water.goalLiters)}L',
                  label: 'Water',
                  progress: isWaterLoading ? 0.0 : water.progress,
                  isLoading: isWaterLoading,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              // Opens the full Exercise Tracking screen.
              child: GestureDetector(
                key: const Key('dashboard_exercise_tile'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const ExerciseScreen(),
                    ),
                  );
                },
                child: SummaryStatTile(
                  icon: Icons.monitor_heart_outlined,
                  iconColor: colors.successFill,
                  progressColor: colors.successFill,
                  value: isExerciseLoading ? '--' : '${exercise.todayMinutes}',
                  unit: 'min',
                  label: 'Exercise',
                  progress: isExerciseLoading ? 0.0 : exercise.progress,
                  isLoading: isExerciseLoading,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              // Opens the full Medications screen.
              child: GestureDetector(
                key: const Key('dashboard_medication_tile'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MedicationScreen(),
                    ),
                  );
                },
                child: SummaryStatTile(
                  icon: Icons.medication_outlined,
                  iconColor: colors.warningFill,
                  progressColor: colors.warningFill,
                  value: isMedicationLoading
                      ? '--'
                      : '${medication.todayTaken}/${medication.todayTotal}',
                  label: 'Medication',
                  progress:
                      isMedicationLoading ? 0.0 : medication.todayProgress,
                  isLoading: isMedicationLoading,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              // Opens the full Meal Tracking screen.
              child: GestureDetector(
                key: const Key('dashboard_meal_tile'),
                onTap: () {
                  Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const MealScreen(),
                    ),
                  );
                },
                child: SummaryStatTile(
                  icon: Icons.restaurant_outlined,
                  iconColor: colors.warningFill,
                  progressColor: colors.warningFill,
                  value: isMealLoading ? '--' : '${meal.totalCalories}',
                  unit: 'kcal',
                  label: 'Meals',
                  progress: isMealLoading ? 0.0 : meal.carbsProgress,
                  isLoading: isMealLoading,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Single daily health summary stat tile with vibrant icon, value, label, and progress bar.
class SummaryStatTile extends StatelessWidget {
  const SummaryStatTile({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.progressColor,
    required this.value,
    this.unit,
    required this.label,
    required this.progress,
    this.isLoading = false,
  });

  final IconData icon;
  final Color iconColor;
  final Color progressColor;
  final String value;
  final String? unit;
  final String label;
  final double progress;
  final bool isLoading;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final clampedProgress = progress.clamp(0.0, 1.0);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            icon,
            color: iconColor,
            size: AppSpacing.lg,
          ),
          const SizedBox(height: AppSpacing.sm),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  value,
                  style: AppTextStyles.h2.copyWith(color: colors.textPrimary),
                ),
                if (unit != null && unit!.isNotEmpty) ...[
                  const SizedBox(width: AppSpacing.xxs),
                  Text(
                    unit!,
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
          const SizedBox(height: AppSpacing.sm),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppRadius.full),
            child: isLoading
                ? LinearProgressIndicator(
                    minHeight: AppSpacing.xs - 2,
                    backgroundColor: colors.bgSurfaceAlt,
                    valueColor: AlwaysStoppedAnimation<Color>(progressColor),
                  )
                : Container(
                    height: AppSpacing.xs - 2,
                    width: double.infinity,
                    color: colors.bgSurfaceAlt,
                    alignment: Alignment.centerLeft,
                    child: FractionallySizedBox(
                      widthFactor: clampedProgress,
                      child: Container(
                        decoration: BoxDecoration(
                          color: progressColor,
                          borderRadius: BorderRadius.circular(AppRadius.full),
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
