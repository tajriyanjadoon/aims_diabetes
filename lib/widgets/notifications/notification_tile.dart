import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/notification_model.dart';

/// Single notification card matching Figma `16 · Notifications` (`54:409`–`54:457`).
///
/// Unread items render with `bgPrimarySubtle`, no drop shadow, and a trailing
/// `9×9` `bgPrimary` indicator dot. Read items render on `bgSurface` with a
/// subtle shadow and no dot.
class NotificationTile extends StatelessWidget {
  const NotificationTile({
    super.key,
    required this.item,
    required this.onTap,
    this.now,
  });

  final NotificationItem item;
  final VoidCallback onTap;

  /// Optional reference clock for relative timestamp formatting (defaults to
  /// `DateTime.now()`).
  final DateTime? now;

  ({IconData icon, Color bg, Color fg}) _categoryVisual(
    AppThemeColors colors,
    NotificationCategory category,
  ) {
    return switch (category) {
      NotificationCategory.medication => (
          icon: Icons.medication_outlined,
          bg: colors.warningSubtle,
          fg: colors.warningText,
        ),
      NotificationCategory.water => (
          icon: Icons.water_drop_outlined,
          bg: colors.infoSubtle,
          fg: colors.infoText,
        ),
      NotificationCategory.glucose => (
          icon: Icons.water_drop_outlined,
          bg: colors.successSubtle,
          fg: colors.successText,
        ),
      NotificationCategory.insight => (
          icon: Icons.auto_awesome_outlined,
          bg: colors.bgPrimarySubtle,
          fg: colors.textBrand,
        ),
      NotificationCategory.risk => (
          icon: Icons.verified_user_outlined,
          bg: colors.successSubtle,
          fg: colors.successText,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final visual = _categoryVisual(colors, item.category);
    final isUnread = !item.isRead;
    final relativeTime = item.formatRelativeTime(now ?? DateTime.now());

    return Material(
      color: isUnread ? colors.bgPrimarySubtle : colors.bgSurface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.sm + 2),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: isUnread ? null : Border.all(color: colors.borderSubtle),
            boxShadow: isUnread
                ? null
                : [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.05),
                      blurRadius: AppSpacing.md,
                      offset: const Offset(0, AppSpacing.xxs),
                    ),
                  ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: visual.bg,
                  borderRadius: BorderRadius.circular(AppRadius.sm + 1),
                ),
                child: Icon(
                  visual.icon,
                  color: visual.fg,
                  size: 22,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        Expanded(
                          child: Text(
                            item.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTextStyles.labelStrong.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.xs),
                        Text(
                          relativeTime,
                          style: AppTextStyles.captionDefault.copyWith(
                            color: colors.textTertiary,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.body,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (isUnread) ...[
                const SizedBox(width: AppSpacing.sm),
                Container(
                  key: Key('notification_unread_dot_${item.id}'),
                  width: 9,
                  height: 9,
                  margin: const EdgeInsets.only(top: 4),
                  decoration: BoxDecoration(
                    color: colors.bgPrimary,
                    shape: BoxShape.circle,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
