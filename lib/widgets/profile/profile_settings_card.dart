import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';

/// Quick-links settings card matching Figma `05 · Profile`
/// (`Settings`, node `26:152`).
///
/// Renders 4 rows with 38×38 tinted icon chips and trailing chevrons, all
/// navigating to `SettingsScreen`. The measurement units row reflects the
/// live [glucoseUnit] value from `SettingsProvider`.
class ProfileSettingsCard extends StatelessWidget {
  const ProfileSettingsCard({
    super.key,
    required this.glucoseUnit,
    required this.onOpenSettings,
  });

  final String glucoseUnit;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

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
        horizontal: AppSpacing.md - 2,
        vertical: AppSpacing.xxs + 2,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _SettingsLinkRow(
            key: const Key('profile_settings_reminders_row'),
            icon: Icons.notifications_none_rounded,
            iconBg: colors.bgPrimarySubtle,
            iconColor: colors.textBrand,
            label: 'Reminders & notifications',
            onTap: onOpenSettings,
          ),
          _divider(colors),
          _SettingsLinkRow(
            key: const Key('profile_settings_units_row'),
            icon: Icons.water_drop_outlined,
            iconBg: colors.infoSubtle,
            iconColor: colors.infoText,
            label: 'Measurement units ($glucoseUnit)',
            onTap: onOpenSettings,
          ),
          _divider(colors),
          _SettingsLinkRow(
            key: const Key('profile_settings_privacy_row'),
            icon: Icons.shield_outlined,
            iconBg: colors.successSubtle,
            iconColor: colors.successText,
            label: 'Privacy & security',
            onTap: onOpenSettings,
          ),
          _divider(colors),
          _SettingsLinkRow(
            key: const Key('profile_settings_help_row'),
            icon: Icons.chat_bubble_outline_rounded,
            iconBg: colors.warningSubtle,
            iconColor: colors.warningText,
            label: 'Help & support',
            onTap: onOpenSettings,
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

class _SettingsLinkRow extends StatelessWidget {
  const _SettingsLinkRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm + 1),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(AppRadius.sm - 1),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 20, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.labelStrong.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}
