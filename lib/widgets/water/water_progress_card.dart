import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/water_model.dart';

/// Hero daily hydration progress card matching Figma `09 · Water Intake`
/// (node `52:165`).
///
/// Displays the blue droplet icon chip, total consumed liters vs. daily goal,
/// percent/mL subtitle, and an 8-droplet progress indicator whose filled count
/// is derived mathematically from `totalMl / (goalMl / 8)` clamped to `0..8`.
class WaterProgressCard extends StatelessWidget {
  const WaterProgressCard({
    super.key,
    required this.summary,
  });

  static const int totalDroplets = 8;

  final WaterDailySummary summary;

  int get filledDroplets {
    if (summary.goalMl <= 0) return 0;
    final stepMl = summary.goalMl / totalDroplets;
    return (summary.totalMl / stepMl).round().clamp(0, totalDroplets);
  }

  String _formatWithCommas(int value) {
    final s = value.toString();
    if (s.length <= 3) return s;
    final buffer = StringBuffer();
    final remainder = s.length % 3;
    if (remainder > 0) {
      buffer.write(s.substring(0, remainder));
      if (s.length > remainder) buffer.write(',');
    }
    for (var i = remainder; i < s.length; i += 3) {
      if (i > remainder) buffer.write(',');
      buffer.write(s.substring(i, i + 3));
    }
    return buffer.toString();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final filled = filledDroplets;
    final percent = summary.percentOfGoal.round();

    return Container(
      key: const Key('water_progress_card'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg,
        vertical: AppSpacing.xl,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: AppSpacing.xl,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: colors.infoSubtle,
              borderRadius: BorderRadius.circular(AppRadius.lg - 2),
            ),
            child: Icon(
              Icons.water_drop_outlined,
              color: colors.infoFill,
              size: 30,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  summary.totalLiters.toStringAsFixed(1),
                  style: AppTextStyles.displayNumber.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs - 2),
                Text(
                  '/ ${summary.goalLiters.toStringAsFixed(1)} L',
                  style: AppTextStyles.bodyLarge.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          Text(
            '$percent% of your daily goal · ${_formatWithCommas(summary.totalMl)} mL',
            textAlign: TextAlign.center,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Wrap(
            key: const Key('water_droplets_row'),
            alignment: WrapAlignment.center,
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: List<Widget>.generate(totalDroplets, (index) {
              final isFilled = index < filled;
              return Icon(
                isFilled
                    ? Icons.water_drop_rounded
                    : Icons.water_drop_outlined,
                size: 22,
                color: isFilled ? colors.infoFill : colors.borderDefault,
              );
            }),
          ),
        ],
      ),
    );
  }
}
