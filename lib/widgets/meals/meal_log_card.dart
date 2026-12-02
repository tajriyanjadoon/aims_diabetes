import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/meal_model.dart';

/// Individual rounded surface card displaying a single [MealLog] in
/// "Today's meals" (Figma `07 · Meal Tracking`, nodes `51:304`–`51:339`).
class MealLogCard extends StatelessWidget {
  const MealLogCard({
    super.key,
    required this.meal,
    this.onTap,
  });

  final MealLog meal;
  final VoidCallback? onTap;

  /// Formats [timestamp] as a 12-hour local clock time (e.g. `8:45 AM`).
  static String formatLoggedTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  Color _badgeColor(AppThemeColors colors, String mealType) {
    switch (mealType.trim().toLowerCase()) {
      case 'breakfast':
        return colors.warningFill;
      case 'lunch':
        return colors.successFill;
      case 'snack':
        return colors.infoFill;
      case 'dinner':
      default:
        return colors.bgPrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final badgeBg = _badgeColor(colors, meal.mealType);

    final cardContent = Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.sm,
        AppSpacing.sm,
        AppSpacing.md - 2,
        AppSpacing.sm,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 54,
            height: 54,
            decoration: BoxDecoration(
              color: badgeBg,
              borderRadius: BorderRadius.circular(AppRadius.md - 1),
            ),
            child: Icon(
              Icons.restaurant_outlined,
              color: colors.textOnPrimary,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        meal.mealType.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.captionStrong.copyWith(
                          color: colors.textBrand,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      formatLoggedTime(meal.loggedAt),
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  meal.foodName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  '${meal.carbsG} g carbs · ${meal.calories} kcal',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return Container(
      key: Key('meal_log_card_${meal.id}'),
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
      child: onTap == null
          ? cardContent
          : Material(
              color: Colors.transparent,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              child: InkWell(
                onTap: onTap,
                borderRadius: BorderRadius.circular(AppRadius.lg),
                child: cardContent,
              ),
            ),
    );
  }
}
