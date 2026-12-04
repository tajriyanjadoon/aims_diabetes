import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Reusable non-diagnostic screening disclaimer banner for the Prediabetes
/// Risk Assessment module (used on both Questionnaire and Results screens).
class RiskDisclaimerBanner extends StatelessWidget {
  const RiskDisclaimerBanner({
    super.key,
    this.text = defaultResultsText,
  });

  /// Default disclaimer copy for Figma `12 · Risk Results` (`54:284`).
  static const String defaultResultsText =
      'A screening estimate, not a diagnosis. Consult your doctor.';

  /// Disclaimer copy for Figma `03 · Risk Assessment` (`22:128`).
  static const String defaultQuestionnaireText =
      'This is a screening tool and does not diagnose diabetes. Consult your doctor for medical advice.';

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm - 2,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 16,
            color: colors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              text,
              style: AppTextStyles.captionDefault.copyWith(
                color: colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
