import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/medication_model.dart';

/// Hero weekly medication adherence card matching Figma `10 · Medication`
/// (node `52:258`).
///
/// Displays the brand-subtle pill icon chip, weekly doses count
/// (`<weeklyTaken> / <weeklyTotal> doses`), and a plain threshold-based
/// supportive subtitle (no medical advice).
class MedicationSummaryCard extends StatelessWidget {
  const MedicationSummaryCard({
    super.key,
    required this.summary,
  });

  final MedicationSummary summary;

  String _supportiveSubtitle() {
    if (summary.weeklyTotal == 0) {
      return 'Add a medication to start tracking your schedule';
    }
    final pct = summary.weeklyAdherencePercent;
    if (pct >= 90) {
      return 'Great adherence this week — keep it up';
    }
    if (pct >= 70) {
      return 'Good progress this week — stay consistent';
    }
    return 'Stay on track with your scheduled doses';
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('medication_summary_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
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
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: colors.bgPrimarySubtle,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Icon(
              Icons.medication_outlined,
              color: colors.textBrand,
              size: 28,
            ),
          ),
          const SizedBox(width: AppSpacing.md - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        '${summary.weeklyTaken} / ${summary.weeklyTotal}',
                        style: AppTextStyles.h1.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.xxs + 1),
                      Text(
                        'doses',
                        style: AppTextStyles.bodyMedium.copyWith(
                          color: colors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  _supportiveSubtitle(),
                  maxLines: 2,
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
