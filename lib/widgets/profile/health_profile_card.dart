import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../models/user_model.dart';
import '../common/status_pill.dart';

/// Health profile summary card matching Figma `05 · Profile`
/// (`Health Profile`, node `26:122`).
///
/// Displays Age, Gender, Height, Weight, and BMI (with semantic [StatusPill]),
/// falling back to `"—"` when a field is not set on [user].
class HealthProfileCard extends StatelessWidget {
  const HealthProfileCard({
    super.key,
    required this.user,
    required this.onEditTap,
  });

  final UserModel? user;
  final VoidCallback onEditTap;

  /// Maps a WHO BMI category label to its semantic [StatusPillType].
  static StatusPillType bmiPillTypeFor(String category) {
    switch (category.trim().toLowerCase()) {
      case 'normal':
        return StatusPillType.success;
      case 'overweight':
        return StatusPillType.warning;
      case 'obese':
        return StatusPillType.danger;
      case 'underweight':
        return StatusPillType.info;
      default:
        return StatusPillType.neutral;
    }
  }

  static String _formatMetric(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toStringAsFixed(1);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    final ageText = user?.age != null ? '${user!.age} years' : '—';
    final genderText =
        (user?.gender != null && user!.gender!.trim().isNotEmpty)
            ? user!.gender!.trim()
            : '—';
    final heightText =
        user?.heightCm != null ? '${_formatMetric(user!.heightCm!)} cm' : '—';
    final weightText =
        user?.weightKg != null ? '${_formatMetric(user!.weightKg!)} kg' : '—';
    final bmiValue = user?.bmi;
    final bmiCategory = user?.bmiCategory?.trim();

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.md - 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Health profile',
                style: AppTextStyles.titleCard.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              InkWell(
                key: const Key('profile_health_edit_button'),
                onTap: onEditTap,
                borderRadius: BorderRadius.circular(AppRadius.sm),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.xxs,
                    vertical: 2,
                  ),
                  child: Text(
                    'Edit',
                    style: AppTextStyles.labelStrong.copyWith(
                      color: colors.textBrand,
                    ),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.xs),
          _HealthRow(label: 'Age', value: ageText),
          _divider(colors),
          _HealthRow(label: 'Gender', value: genderText),
          _divider(colors),
          _HealthRow(label: 'Height', value: heightText),
          _divider(colors),
          _HealthRow(label: 'Weight', value: weightText),
          _divider(colors),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 1),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'BMI',
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                if (bmiValue != null)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        bmiValue.toStringAsFixed(1),
                        style: AppTextStyles.labelStrong.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                      if (bmiCategory != null && bmiCategory.isNotEmpty) ...[
                        const SizedBox(width: AppSpacing.xs),
                        StatusPill(
                          key: const Key('profile_bmi_pill'),
                          label: bmiCategory,
                          type: bmiPillTypeFor(bmiCategory),
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.xs,
                            vertical: 3,
                          ),
                        ),
                      ],
                    ],
                  )
                else
                  Text(
                    '—',
                    style: AppTextStyles.labelStrong.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider(AppThemeColors colors) {
    return Divider(
      height: 1,
      thickness: 1,
      color: colors.borderSubtle,
    );
  }
}

class _HealthRow extends StatelessWidget {
  const _HealthRow({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm - 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: AppTextStyles.bodyDefault.copyWith(
              color: colors.textSecondary,
            ),
          ),
          Text(
            value,
            style: AppTextStyles.labelStrong.copyWith(
              color: colors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}
