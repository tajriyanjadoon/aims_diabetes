import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/chat_conversation_model.dart';

/// Single saved conversation row matching Figma `02a · Chat History` (`124:470`).
///
/// Displays a 40×40 semantic category icon tile, title + trailing compact
/// timestamp, and a 2-line preview snippet.
class ConversationTile extends StatelessWidget {
  const ConversationTile({
    super.key,
    required this.conversation,
    this.onTap,
  });

  final ChatConversation conversation;
  final VoidCallback? onTap;

  static (Color bg, Color fg, IconData icon) styleForCategory(
    AppThemeColors colors,
    ChatConversationCategory category,
  ) {
    switch (category) {
      case ChatConversationCategory.general:
        return (
          colors.bgPrimarySubtle,
          colors.textBrand,
          Icons.auto_awesome_rounded,
        );
      case ChatConversationCategory.mealScan:
        return (
          colors.warningSubtle,
          colors.warningText,
          Icons.camera_alt_outlined,
        );
      case ChatConversationCategory.glucose:
        return (
          colors.infoSubtle,
          colors.infoText,
          Icons.water_drop_outlined,
        );
      case ChatConversationCategory.exercise:
        return (
          colors.successSubtle,
          colors.successText,
          Icons.monitor_heart_outlined,
        );
      case ChatConversationCategory.medication:
        return (
          colors.bgPrimarySubtle,
          colors.textBrand,
          Icons.medication_outlined,
        );
    }
  }

  /// Formats [timestamp] compactly for the history row:
  /// - Today or Yesterday → clock time (`2:11 PM`, `9:02 AM`)
  /// - Previous 7 days → weekday (`Mon`, `Sun`)
  /// - Older → short date (`Nov 28`)
  static String formatCompactTime(DateTime timestamp, {DateTime? now}) {
    final local = timestamp.toLocal();
    final ref = (now ?? DateTime.now()).toLocal();
    final today = DateTime(ref.year, ref.month, ref.day);
    final date = DateTime(local.year, local.month, local.day);
    final diffDays = today.difference(date).inDays;

    if (diffDays <= 1 && diffDays >= 0) {
      final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
      final minute = local.minute.toString().padLeft(2, '0');
      final period = local.hour >= 12 ? 'PM' : 'AM';
      return '$hour12:$minute $period';
    }

    if (diffDays > 1 && diffDays <= 7) {
      const weekdays = <String>[
        'Mon',
        'Tue',
        'Wed',
        'Thu',
        'Fri',
        'Sat',
        'Sun',
      ];
      return weekdays[local.weekday - 1];
    }

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[local.month - 1]} ${local.day}';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final (tileBg, tileFg, icon) =
        styleForCategory(colors, conversation.category);
    final timeLabel = formatCompactTime(conversation.updatedAt);

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: tileBg,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 20, color: tileFg),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        conversation.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xs),
                    Text(
                      timeLabel,
                      maxLines: 1,
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  conversation.preview,
                  maxLines: 2,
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

    if (onTap == null) return content;

    return InkWell(
      key: Key('conversation_tile_${conversation.id}'),
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: content,
    );
  }
}
