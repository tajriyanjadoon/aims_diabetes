import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/risk_model.dart';

/// Score breakdown section & card for Figma `12 · Risk Results` (`54:245`–`54:261`).
///
/// Renders every answered [RiskFactorScore] row with its factor label, selected
/// option summary, and point contribution so the rows sum to the total score.
class RiskBreakdownCard extends StatelessWidget {
  const RiskBreakdownCard({
    super.key,
    required this.factors,
  });

  final List<RiskFactorScore> factors;

  static String formatPoints(int points) =>
      points == 1 ? '1 pt' : '$points pts';

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Score breakdown',
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          key: const Key('risk_breakdown_card'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xxs + 2,
          ),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: colors.borderSubtle),
            boxShadow: [
              BoxShadow(
                color: colors.textPrimary.withValues(alpha: 0.05),
                blurRadius: AppSpacing.md,
                offset: const Offset(0, AppSpacing.xxs),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < factors.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.borderSubtle,
                  ),
                _BreakdownRow(factor: factors[i]),
              ],
            ],
          ),
        ),
      ],
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({required this.factor});

  final RiskFactorScore factor;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final displayLabel = factor.selectedOptionLabel.trim().isNotEmpty
        ? '${factor.label} (${factor.selectedOptionLabel})'
        : factor.label;

    return Padding(
      key: Key('risk_breakdown_row_${factor.factorKey}'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              displayLabel,
              style: AppTextStyles.bodyDefault.copyWith(
                color: colors.textSecondary,
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Text(
            RiskBreakdownCard.formatPoints(factor.points),
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
