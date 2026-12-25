import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_model.dart';

/// Reusable row displaying a single [WaterLog] entry inside the grouped
/// "Today's intake" card (Figma `09 · Water Intake`, node `52:201`).
class WaterLogTile extends StatelessWidget {
  const WaterLogTile({
    super.key,
    required this.log,
    this.onTap,
  });

  final WaterLog log;
  final VoidCallback? onTap;

  /// Formats [timestamp] as local clock time (e.g. `10:15 AM`).
  static String formatClockTime(DateTime timestamp) {
    final local = timestamp.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final content = Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: colors.infoSubtle,
              borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            ),
            child: Icon(
              Icons.water_drop_outlined,
              color: colors.infoFill,
              size: 20,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '+${log.amountMl} mL',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  'Water',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            formatClockTime(log.recordedAt),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTextStyles.captionStrong.copyWith(
              color: colors.textSecondary,
            ),
          ),
        ],
      ),
    );

    if (onTap == null) return content;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: content,
    );
  }
}
