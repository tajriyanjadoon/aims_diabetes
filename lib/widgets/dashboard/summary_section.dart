import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';
import '../../models/water_model.dart';
import '../../screens/exercise/exercise_screen.dart';
import '../../screens/water/water_screen.dart';

/// "Today's summary" dashboard section matching Figma node `9:28`.
///
/// Renders 3 equal [SummaryStatTile] cards:
/// - Water: sourced from `WaterProvider` ([WaterDailySummary]) as the single
///   source of truth (`DashboardData.water` is left unused for now).
/// - Exercise & Medication: still driven by [DashboardData] sub-models.
class SummarySection extends StatelessWidget {
  const SummarySection({
    super.key,
    required this.water,
    this.isWaterLoading = false,
    required this.exercise,
    required this.medication,
  });

  final WaterDailySummary water;
  final bool isWaterLoading;
  final DashboardExerciseSummary exercise;
  final DashboardMedicationSummary medication;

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
        Text(
          "Today's summary",
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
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
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              // TEMPORARY (Task 3a): Makes the Home Exercise tile tappable so
              // ExerciseScreen is device-testable. Full wiring is Task 5.
              child: GestureDetector(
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
                  value: '${exercise.activeMinutes}',
                  unit: 'min',
                  label: 'Exercise',
                  progress: exercise.progress,
                ),
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: SummaryStatTile(
                icon: Icons.medication_outlined,
                iconColor: colors.warningFill,
                progressColor: colors.warningFill,
                value: '${medication.takenDoses}/${medication.totalDoses}',
                label: 'Medication',
                progress: medication.progress,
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
  });

  final IconData icon;
  final Color iconColor;
  final Color progressColor;
  final String value;
  final String? unit;
  final String label;
  final double progress;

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
            child: Container(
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
