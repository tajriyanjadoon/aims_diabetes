import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/vision_model.dart';

/// Semantic glycemic load banner for Figma `11 · Vision AI` (`52:394`).
///
/// Maps [GlycemicLoadLevel] to semantic theme tokens (`low` → success,
/// `moderate` → warning, `high` → danger) with a `10×10` indicator dot,
/// level label, and explanatory note.
class VisionGlycemicBanner extends StatelessWidget {
  const VisionGlycemicBanner({
    super.key,
    required this.level,
    required this.note,
  });

  final GlycemicLoadLevel level;
  final String note;

  ({Color bg, Color dot, Color text}) _semantic(
    AppThemeColors colors,
    GlycemicLoadLevel level,
  ) {
    return switch (level) {
      GlycemicLoadLevel.low => (
          bg: colors.successSubtle,
          dot: colors.successFill,
          text: colors.successText,
        ),
      GlycemicLoadLevel.moderate => (
          bg: colors.warningSubtle,
          dot: colors.warningFill,
          text: colors.warningText,
        ),
      GlycemicLoadLevel.high => (
          bg: colors.dangerSubtle,
          dot: colors.dangerFill,
          text: colors.dangerText,
        ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final semantic = _semantic(colors, level);

    return Container(
      key: const Key('vision_glycemic_banner'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm + 2,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: semantic.bg,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(
              color: semantic.dot,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: AppSpacing.sm - 2),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  level.label,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: semantic.text,
                  ),
                ),
                const SizedBox(height: 1),
                Text(
                  note,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: semantic.text,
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
