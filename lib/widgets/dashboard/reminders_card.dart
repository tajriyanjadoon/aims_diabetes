import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';
import '../../screens/dashboard/reminders_screen.dart';

/// "Reminders" section for the Home Dashboard matching Figma node `9:64`.
///
/// Renders the section header with a `"See all"` link followed by a grouped
/// surface card listing each [DashboardReminder] row with bare semantic icons.
class RemindersCard extends StatelessWidget {
  const RemindersCard({
    super.key,
    required this.reminders,
    this.onReminderTap,
    this.onSeeAllTap,
  });

  final List<DashboardReminder> reminders;
  final ValueChanged<DashboardReminder>? onReminderTap;
  final VoidCallback? onSeeAllTap;

  void _handleSeeAllTap(BuildContext context) {
    if (onSeeAllTap != null) {
      onSeeAllTap!();
      return;
    }
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const RemindersScreen(),
      ),
    );
  }

  static IconData iconForCategory(String category) {
    switch (category.trim().toLowerCase()) {
      case 'medication':
      case 'med':
      case 'pill':
        return Icons.medication_outlined;
      case 'water':
      case 'hydration':
        return Icons.water_drop_outlined;
      case 'meal':
      case 'food':
        return Icons.restaurant_outlined;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  static Color colorForCategory(AppThemeColors colors, String category) {
    switch (category.trim().toLowerCase()) {
      case 'medication':
      case 'med':
      case 'pill':
        return colors.warningFill;
      case 'water':
      case 'hydration':
        return colors.infoFill;
      case 'meal':
      case 'food':
        return colors.successFill;
      default:
        return colors.bgPrimary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      key: const Key('dashboard_reminders_section'),
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Reminders',
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
            InkWell(
              key: const Key('dashboard_reminders_see_all'),
              onTap: () => _handleSeeAllTap(context),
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
                      'See all',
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
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: reminders.isEmpty
              ? Padding(
                  padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
                  child: Text(
                    'No reminders scheduled for today.',
                    style: AppTextStyles.bodyDefault.copyWith(
                      color: colors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                )
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (var i = 0; i < reminders.length; i++) ...[
                      if (i > 0)
                        Divider(
                          height: 1,
                          thickness: 1,
                          color: colors.borderSubtle,
                        ),
                      ReminderRow(
                        icon: iconForCategory(reminders[i].category),
                        iconColor:
                            colorForCategory(colors, reminders[i].category),
                        title: reminders[i].title,
                        subtitle: reminders[i].subtitle,
                        timeLabel: reminders[i].timeLabel,
                        onTap: onReminderTap == null
                            ? null
                            : () => onReminderTap!(reminders[i]),
                      ),
                    ],
                  ],
                ),
        ),
      ],
    );
  }
}

/// Reusable reminder row shared by [RemindersCard] and [RemindersScreen].
class ReminderRow extends StatelessWidget {
  const ReminderRow({
    super.key,
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    this.onTap,
  });

  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String timeLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final row = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Icon(icon, color: iconColor, size: AppSpacing.xl),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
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
          Text(
            timeLabel,
            style: AppTextStyles.captionStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return row;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: row,
    );
  }
}
