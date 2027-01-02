import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../models/risk_model.dart';

/// Selectable answer option card for Figma `03 · Risk Assessment` (`22:89`–`22:116`).
///
/// Displays a `24×24` leading selection circle, option label, and point value
/// caption (`"0 points"`, `"1 point"`, etc.), styled exclusively with theme tokens.
class RiskOptionTile extends StatelessWidget {
  const RiskOptionTile({
    super.key,
    required this.option,
    required this.isSelected,
    required this.onTap,
    this.enabled = true,
  });

  final RiskOption option;
  final bool isSelected;
  final VoidCallback onTap;
  final bool enabled;

  static String formatPoints(int points) =>
      points == 1 ? '1 point' : '$points points';

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: isSelected ? colors.bgPrimarySubtle : colors.bgSurface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Container(
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(
              color: isSelected ? colors.borderBrand : colors.borderSubtle,
              width: isSelected ? 2.0 : 1.5,
            ),
            boxShadow: isSelected
                ? null
                : [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.05),
                      blurRadius: AppSpacing.md,
                      offset: const Offset(0, AppSpacing.xxs),
                    ),
                  ],
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  color: isSelected ? colors.bgPrimary : colors.bgSurface,
                  shape: BoxShape.circle,
                  border: isSelected
                      ? null
                      : Border.all(
                          color: colors.borderDefault,
                          width: 2.0,
                        ),
                ),
                child: isSelected
                    ? Icon(
                        Icons.check_rounded,
                        size: 15,
                        color: colors.textOnPrimary,
                      )
                    : null,
              ),
              const SizedBox(width: AppSpacing.sm + 2),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      option.label,
                      style: AppTextStyles.labelButton.copyWith(
                        color: isSelected
                            ? colors.textBrand
                            : colors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      formatPoints(option.points),
                      style: AppTextStyles.captionDefault.copyWith(
                        color: colors.textTertiary,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
