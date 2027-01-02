import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';

/// Prompts the user to confirm deleting [item], invokes
/// [NotificationProvider.deleteNotification], and surfaces any failure in a
/// floating SnackBar.
Future<void> confirmAndDeleteNotification(
  BuildContext context,
  NotificationItem item,
) async {
  final provider = context.read<NotificationProvider>();
  if (provider.isUpdating) return;

  final colors = context.appColors;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      backgroundColor: colors.bgSurface,
      title: Text(
        'Delete notification?',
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
          key: const Key('notification_cancel_delete_button'),
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: Text(
            'Cancel',
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ),
        TextButton(
          key: const Key('notification_confirm_delete_button'),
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
  if (provider.isUpdating) return;

  final ok = await provider.deleteNotification(item.id);
  if (!ok && context.mounted) {
    final message = provider.errorMessage ??
        'Unable to delete notification. Please try again.';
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
    this.onDelete,
    this.now,
  });

  final NotificationItem item;
  final VoidCallback onTap;
  final VoidCallback? onDelete;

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
              if (onDelete != null) ...[
                const SizedBox(width: AppSpacing.xxs),
                IconButton(
                  key: Key('notification_delete_button_${item.id}'),
                  onPressed: onDelete,
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    size: 19,
                    color: colors.textTertiary,
                  ),
                  tooltip: 'Delete notification',
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 32,
                    minHeight: 32,
                  ),
                  splashRadius: 18,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
