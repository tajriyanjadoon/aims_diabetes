import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/vision_model.dart';

/// 2×2 "Estimated nutrition" grid for Figma `11 · Vision AI` (`52:354`–`52:393`).
///
/// Displays Calories (`warningSubtle`), Carbs (`bgPrimarySubtle`), Protein
/// (`successSubtle`), and Fat (`infoSubtle`) using semantic theme tokens only.
class VisionNutritionGrid extends StatelessWidget {
  const VisionNutritionGrid({
    super.key,
    required this.result,
  });

  final VisionScanResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      key: const Key('vision_nutrition_grid'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Estimated nutrition',
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _MacroTile(
                key: const Key('vision_macro_calories'),
                badgeColor: colors.warningSubtle,
                iconColor: colors.warningText,
                icon: Icons.local_fire_department_outlined,
                value: '${result.calories}',
                unit: 'kcal',
                label: 'Calories',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MacroTile(
                key: const Key('vision_macro_carbs'),
                badgeColor: colors.bgPrimarySubtle,
                iconColor: colors.textBrand,
                icon: Icons.grain_outlined,
                value: '${result.carbsG}',
                unit: 'g',
                label: 'Carbs',
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        Row(
          children: [
            Expanded(
              child: _MacroTile(
                key: const Key('vision_macro_protein'),
                badgeColor: colors.successSubtle,
                iconColor: colors.successText,
                icon: Icons.fitness_center_outlined,
                value: '${result.proteinG}',
                unit: 'g',
                label: 'Protein',
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: _MacroTile(
                key: const Key('vision_macro_fat'),
                badgeColor: colors.infoSubtle,
                iconColor: colors.infoText,
                icon: Icons.water_drop_outlined,
                value: '${result.fatG}',
                unit: 'g',
                label: 'Fat',
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _MacroTile extends StatelessWidget {
  const _MacroTile({
    super.key,
    required this.badgeColor,
    required this.iconColor,
    required this.icon,
    required this.value,
    required this.unit,
    required this.label,
  });

  final Color badgeColor;
  final Color iconColor;
  final IconData icon;
  final String value;
  final String unit;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.all(AppSpacing.sm + 2),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: badgeColor,
              borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            ),
            child: Icon(icon, color: iconColor, size: 18),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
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
                      style: AppTextStyles.h3.copyWith(
                        color: colors.textPrimary,
                      ),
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
          ),
        ],
      ),
    );
  }
}
