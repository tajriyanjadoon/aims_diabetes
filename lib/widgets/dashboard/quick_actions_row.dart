import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../screens/dashboard/main_shell.dart';
import '../../screens/glucose/add_glucose_reading_screen.dart';
import '../../screens/risk_assessment/risk_assessment_screen.dart';
import '../../screens/vision_ai/vision_screen.dart';

enum _QuickActionTone { brand, info, success, warning }

class _QuickActionItem {
  const _QuickActionItem({
    required this.label,
    required this.icon,
    required this.tone,
  });

  final String label;
  final IconData icon;
  final _QuickActionTone tone;
}

/// Horizontal row of 4 fixed dashboard quick actions matching Figma node `9:5`.
///
/// Renders Ask AI, Log Sugar, Risk Test, and Scan Meal as evenly spaced uniform
/// neutral surface tiles with vibrant semantic fill-coloured icons. Tapping any
/// tile displays a `"<label> — Coming soon"` SnackBar until the target feature
/// screens are built in later phases.
class QuickActionsRow extends StatelessWidget {
  const QuickActionsRow({super.key});

  static const List<_QuickActionItem> _actions = <_QuickActionItem>[
    _QuickActionItem(
      label: 'Ask AI',
      icon: Icons.auto_awesome_outlined,
      tone: _QuickActionTone.brand,
    ),
    _QuickActionItem(
      label: 'Log Sugar',
      icon: Icons.water_drop_outlined,
      tone: _QuickActionTone.info,
    ),
    _QuickActionItem(
      label: 'Risk Test',
      icon: Icons.verified_user_outlined,
      tone: _QuickActionTone.success,
    ),
    _QuickActionItem(
      label: 'Scan Meal',
      icon: Icons.camera_alt_outlined,
      tone: _QuickActionTone.warning,
    ),
  ];

  Color _iconColor(AppThemeColors colors, _QuickActionTone tone) {
    switch (tone) {
      case _QuickActionTone.brand:
        return colors.bgPrimary;
      case _QuickActionTone.info:
        return colors.infoFill;
      case _QuickActionTone.success:
        return colors.successFill;
      case _QuickActionTone.warning:
        return colors.warningFill;
    }
  }

  void _onActionTap(BuildContext context, String label) {
    if (label == 'Ask AI') {
      MainShellScope.of(context)?.selectTab(1);
      return;
    }

    if (label == 'Log Sugar') {
      // Pops with the "Reading added" SnackBar on save. Note: the Home
      // GlucoseCard reflects its own mock source until backend integration.
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const AddGlucoseReadingScreen(),
        ),
      );
      return;
    }

    if (label == 'Risk Test') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const RiskAssessmentScreen(),
        ),
      );
      return;
    }

    if (label == 'Scan Meal') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const VisionScreen(),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label — Coming soon'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Row(
      key: const Key('dashboard_quick_actions_row'),
      children: [
        for (var i = 0; i < _actions.length; i++) ...[
          if (i > 0) const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: _QuickActionTile(
              label: _actions[i].label,
              icon: _actions[i].icon,
              iconColor: _iconColor(colors, _actions[i].tone),
              onTap: () => _onActionTap(context, _actions[i].label),
            ),
          ),
        ],
      ],
    );
  }
}

class _QuickActionTile extends StatelessWidget {
  const _QuickActionTile({
    required this.label,
    required this.icon,
    required this.iconColor,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: colors.bgSurface,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xs,
            vertical: AppSpacing.md,
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: colors.borderSubtle),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                color: iconColor,
                size: AppSpacing.xl,
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: AppTextStyles.captionStrong.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
