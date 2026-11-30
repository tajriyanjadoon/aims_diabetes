import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';

/// Prediabetes Risk card for the Home Dashboard matching Figma node `10:44`.
///
/// Displays the CDC Risk Test summary, a flat semantic risk-level indicator
/// derived from [DashboardRiskSummary.riskLevel], and a `"Retake test"` link.
class RiskCard extends StatelessWidget {
  const RiskCard({
    super.key,
    required this.risk,
  });

  final DashboardRiskSummary risk;

  Color _colorForLevel(AppThemeColors colors, String level) {
    final normalized = level.trim().toLowerCase();
    if (normalized.contains('low')) return colors.successText;
    if (normalized.contains('moderate') || normalized.contains('medium')) {
      return colors.warningText;
    }
    if (normalized.contains('high')) return colors.dangerText;
    return colors.infoText;
  }

  void _onRetakeTap(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Prediabetes Risk Test — Coming soon'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final riskColor = _colorForLevel(colors, risk.riskLevel);
    final updated = risk.updatedLabel?.trim() ?? '';
    final subtitle = updated.isNotEmpty
        ? '${risk.assessmentName} · $updated'
        : risk.assessmentName;

    return Container(
      key: const Key('dashboard_risk_card'),
      padding: const EdgeInsets.all(AppSpacing.lg),
      decoration: BoxDecoration(
        color: colors.bgPrimarySubtle,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: colors.bgSurface,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(
                  Icons.verified_user_outlined,
                  color: colors.textBrand,
                  size: 24,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Prediabetes Risk',
                      style: AppTextStyles.titleCard.copyWith(
                        color: colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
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
          const SizedBox(height: AppSpacing.md),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.xs,
              runSpacing: AppSpacing.xs,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: AppSpacing.xs,
                      height: AppSpacing.xs,
                      decoration: BoxDecoration(
                        color: riskColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.xxs + 2),
                    Text(
                      risk.riskLevel,
                      style: AppTextStyles.labelStrong.copyWith(
                        color: riskColor,
                      ),
                    ),
                  ],
                ),
                InkWell(
                  key: const Key('dashboard_risk_retake'),
                  onTap: () => _onRetakeTap(context),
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
                          'Retake test',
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
          ),
        ],
      ),
    );
  }
}
