import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/risk_model.dart';

/// Hero summary card for Figma `12 · Risk Results` (`54:230`).
///
/// Displays a semantic shield badge, the classified [RiskLevel] heading,
/// CDC subtitle, a 3-segment Low / Moderate / High band indicator bar, and
/// the numeric score out of `maxScore`.
class RiskResultHeroCard extends StatelessWidget {
  const RiskResultHeroCard({
    super.key,
    required this.result,
  });

  final RiskResult result;

  static ({Color fill, Color subtle, Color text}) colorsForLevel(
    AppThemeColors colors,
    RiskLevel level,
  ) {
    return switch (level) {
      RiskLevel.low => (
          fill: colors.successFill,
          subtle: colors.successSubtle,
          text: colors.successText,
        ),
      RiskLevel.moderate => (
          fill: colors.warningFill,
          subtle: colors.warningSubtle,
          text: colors.warningText,
        ),
      RiskLevel.high => (
          fill: colors.dangerFill,
          subtle: colors.dangerSubtle,
          text: colors.dangerText,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final activeSemantic = colorsForLevel(colors, result.riskLevel);

    return Container(
      key: const Key('risk_result_hero_card'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.lg - 2,
        vertical: AppSpacing.xl - 2,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xxl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.08),
            blurRadius: AppSpacing.xl,
            offset: const Offset(0, AppSpacing.xs),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            key: const Key('risk_result_shield_badge'),
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: activeSemantic.subtle,
              borderRadius: BorderRadius.circular(AppRadius.lg - 2),
            ),
            child: Icon(
              Icons.verified_user_outlined,
              color: activeSemantic.text,
              size: 30,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            result.riskLevel.label,
            key: const Key('risk_result_level_label'),
            textAlign: TextAlign.center,
            style: AppTextStyles.h1.copyWith(color: activeSemantic.text),
          ),
          const SizedBox(height: AppSpacing.xxs),
          Text(
            'Based on the CDC Prediabetes Risk Test',
            textAlign: TextAlign.center,
            style: AppTextStyles.captionDefault.copyWith(
              color: colors.textTertiary,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Row(
            key: const Key('risk_band_bar'),
            children: [
              for (var i = 0; i < RiskLevel.values.length; i++) ...[
                if (i > 0) const SizedBox(width: 5),
                Expanded(
                  child: _BandSegment(
                    band: RiskLevel.values[i],
                    isActive: RiskLevel.values[i] == result.riskLevel,
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            'Your score: ${result.score} out of ${result.maxScore} points',
            key: const Key('risk_result_score_text'),
            textAlign: TextAlign.center,
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _BandSegment extends StatelessWidget {
  const _BandSegment({
    required this.band,
    required this.isActive,
  });

  final RiskLevel band;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final semantic = RiskResultHeroCard.colorsForLevel(colors, band);

    return Container(
      key: Key('risk_band_segment_${band.key}'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.xxs,
        vertical: AppSpacing.xs + 1,
      ),
      decoration: BoxDecoration(
        color: isActive ? semantic.fill : semantic.subtle,
        borderRadius: BorderRadius.circular(AppRadius.xs + 2),
      ),
      alignment: Alignment.center,
      child: Text(
        band.shortLabel,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppTextStyles.captionStrong.copyWith(
          color: isActive ? colors.textOnPrimary : colors.textTertiary,
        ),
      ),
    );
  }
}
