import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/risk_model.dart';
import 'risk_result_hero_card.dart';

/// Recommendations section & card for Figma `12 · Risk Results` (`54:262`–`54:280`).
///
/// Renders non-diagnostic guidance rows with a `34×34` semantic check badge
/// tinted to match the computed [RiskLevel].
class RiskRecommendationsCard extends StatelessWidget {
  const RiskRecommendationsCard({
    super.key,
    required this.recommendations,
    required this.riskLevel,
  });

  final List<String> recommendations;
  final RiskLevel riskLevel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final semantic = RiskResultHeroCard.colorsForLevel(colors, riskLevel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          'Recommendations',
          style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
        ),
        const SizedBox(height: AppSpacing.md),
        Container(
          key: const Key('risk_recommendations_card'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.sm + 2,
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
              for (var i = 0; i < recommendations.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.borderSubtle,
                  ),
                Padding(
                  key: Key('risk_recommendation_row_$i'),
                  padding: const EdgeInsets.symmetric(
                    vertical: AppSpacing.sm + 1,
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: semantic.subtle,
                          borderRadius: BorderRadius.circular(AppRadius.sm - 1),
                        ),
                        child: Icon(
                          Icons.check_rounded,
                          color: semantic.text,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Text(
                          recommendations[i],
                          style: AppTextStyles.bodyDefault.copyWith(
                            color: colors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
