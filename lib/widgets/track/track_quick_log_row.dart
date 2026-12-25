import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Horizontal 5-tile "Log an entry" quick-action row matching Figma
/// `04 · Health Tracking` (node `24:110`).
///
/// Renders Glucose, Meal, Exercise, Meds, and Water tiles with semantic icon
/// chips and `FittedBox` labels to prevent overflow on narrow screens.
class TrackQuickLogRow extends StatelessWidget {
  const TrackQuickLogRow({
    super.key,
    required this.onGlucoseTap,
    required this.onMealTap,
    required this.onExerciseTap,
    required this.onMedsTap,
    required this.onWaterTap,
  });

  final VoidCallback onGlucoseTap;
  final VoidCallback onMealTap;
  final VoidCallback onExerciseTap;
  final VoidCallback onMedsTap;
  final VoidCallback onWaterTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      key: const Key('track_quick_log_row'),
      children: [
        Expanded(
          child: _QuickLogTile(
            key: const Key('track_quick_glucose'),
            label: 'Glucose',
            icon: Icons.water_drop_outlined,
            iconBg: colors.infoSubtle,
            iconColor: colors.infoFill,
            onTap: onGlucoseTap,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickLogTile(
            key: const Key('track_quick_meal'),
            label: 'Meal',
            icon: Icons.restaurant_outlined,
            iconBg: colors.warningSubtle,
            iconColor: colors.warningFill,
            onTap: onMealTap,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickLogTile(
            key: const Key('track_quick_exercise'),
            label: 'Exercise',
            icon: Icons.monitor_heart_outlined,
            iconBg: colors.successSubtle,
            iconColor: colors.successFill,
            onTap: onExerciseTap,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickLogTile(
            key: const Key('track_quick_meds'),
            label: 'Meds',
            icon: Icons.medication_outlined,
            iconBg: colors.bgPrimarySubtle,
            iconColor: colors.textBrand,
            onTap: onMedsTap,
          ),
        ),
        const SizedBox(width: AppSpacing.xs),
        Expanded(
          child: _QuickLogTile(
            key: const Key('track_quick_water'),
            label: 'Water',
            icon: Icons.local_drink_outlined,
            iconBg: colors.infoSubtle,
            iconColor: colors.infoFill,
            onTap: onWaterTap,
          ),
        ),
      ],
    );
  }
}

class _QuickLogTile extends StatelessWidget {
  const _QuickLogTile({
    super.key,
    required this.label,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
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
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.lg),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xxs,
              vertical: AppSpacing.sm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: iconBg,
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                  ),
                  child: Icon(icon, color: iconColor, size: 20),
                ),
                const SizedBox(height: AppSpacing.xs - 1),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.overline.copyWith(
                      color: colors.textSecondary,
                      letterSpacing: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
