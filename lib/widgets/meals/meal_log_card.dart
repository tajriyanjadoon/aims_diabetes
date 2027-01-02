import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/meal_model.dart';
import '../../providers/meal_provider.dart';

/// Prompts the user to confirm deleting [meal], invokes
/// [MealProvider.deleteMeal], and surfaces any failure in a floating SnackBar.
Future<void> confirmAndDeleteMealEntry(
  BuildContext context,
  MealLog meal,
) async {
  final provider = context.read<MealProvider>();
  if (provider.isSaving) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete meal?',
        style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
      ),
      content: Text(
        "This can't be undone.",
        style: AppTextStyles.bodyDefault.copyWith(
          color: colors.textSecondary,
        ),
      ),
      actions: [
        TextButton(
          key: const Key('meal_cancel_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TextButton(
          key: const Key('meal_confirm_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: Text(
            'Delete',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.dangerText,
            ),
          ),
        ),
      ],
    ),
  );

  if (confirmed != true || !context.mounted) return;
  if (provider.isSaving) return;

  final ok = await provider.deleteMeal(meal.id);
  if (!ok && context.mounted) {
    final message =
        provider.errorMessage ?? 'Unable to delete meal. Please try again.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }
}

/// Individual rounded surface card displaying a single [MealLog] in
/// "Today's meals" (Figma `07 · Meal Tracking`, nodes `51:304`–`51:339`).
class MealLogCard extends StatelessWidget {
  const MealLogCard({
    super.key,
    required this.meal,
    this.onTap,
    this.onDelete,
  });

  final MealLog meal;
  final VoidCallback? onTap;
  final VoidCallback? onDelete;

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
          if (onDelete != null) ...[
            const SizedBox(width: AppSpacing.xxs),
            IconButton(
              key: Key('meal_delete_button_${meal.id}'),
              onPressed: onDelete,
              icon: Icon(
                Icons.delete_outline_rounded,
                size: 19,
                color: colors.textTertiary,
              ),
              tooltip: 'Delete meal',
              visualDensity: VisualDensity.compact,
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(
                minWidth: 36,
                minHeight: 36,
              ),
              splashRadius: 20,
            ),
          ],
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
