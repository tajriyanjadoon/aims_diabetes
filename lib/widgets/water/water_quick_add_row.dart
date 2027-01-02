import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/water_provider.dart';

/// Quick-add water action row matching Figma `09 · Water Intake` (node `52:190`).
///
/// Renders 3 equal-width buttons:
/// - `+250 mL` and `+500 mL` (styled `infoSubtle` / `infoText`, logging immediately
///   via [WaterProvider.addWater] and disabled while saving to prevent double taps).
/// - `Custom` (outlined surface button invoking [onCustomTap]).
class WaterQuickAddRow extends StatelessWidget {
  const WaterQuickAddRow({
    super.key,
    required this.onCustomTap,
  });

  final VoidCallback onCustomTap;

  Future<void> _logAmount(BuildContext context, int amountMl) async {
    final provider = context.read<WaterProvider>();
    if (provider.isSaving) return;

    final ok = await provider.addWater(amountMl);
    if (!context.mounted) return;

    final message = ok
        ? '+$amountMl mL logged'
        : (provider.errorMessage ?? 'Unable to log water. Please try again.');

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isSaving = context.select<WaterProvider, bool>((p) => p.isSaving);

    return Row(
      key: const Key('water_quick_add_row'),
      children: [
        Expanded(
          child: _QuickAddButton(
            key: const Key('water_quick_add_250'),
            label: '+250 mL',
            backgroundColor: colors.infoSubtle,
            textColor: colors.infoText,
            enabled: !isSaving,
            onTap: () => _logAmount(context, 250),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _QuickAddButton(
            key: const Key('water_quick_add_500'),
            label: '+500 mL',
            backgroundColor: colors.infoSubtle,
            textColor: colors.infoText,
            enabled: !isSaving,
            onTap: () => _logAmount(context, 500),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _QuickAddButton(
            key: const Key('water_quick_add_custom'),
            label: 'Custom',
            backgroundColor: colors.bgSurface,
            textColor: colors.textPrimary,
            borderColor: colors.borderDefault,
            enabled: !isSaving,
            onTap: onCustomTap,
          ),
        ),
      ],
    );
  }
}

class _QuickAddButton extends StatelessWidget {
  const _QuickAddButton({
    super.key,
    required this.label,
    required this.backgroundColor,
    required this.textColor,
    this.borderColor,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final Color backgroundColor;
  final Color textColor;
  final Color? borderColor;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      duration: const Duration(milliseconds: 140),
      opacity: enabled ? 1.0 : 0.55,
      child: Material(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(AppRadius.md),
          child: Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.xs,
              vertical: AppSpacing.sm + 1,
            ),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: borderColor != null
                  ? Border.all(color: borderColor!, width: 1.5)
                  : null,
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                label,
                maxLines: 1,
                style: AppTextStyles.labelButton.copyWith(color: textColor),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
