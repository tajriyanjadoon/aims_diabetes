import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// 3-option segmented pill selector for medication schedule frequency
/// (`Once daily`, `Twice daily`, `3× daily`) matching Figma
/// `21 · Add Medication` (node `59:492`).
///
/// Controlled widget: the parent owns [selected] and receives updates via
/// [onChanged].
class FrequencySelector extends StatelessWidget {
  const FrequencySelector({
    super.key,
    required this.selected,
    required this.onChanged,
    this.options = defaultOptions,
    this.enabled = true,
  });

  static const List<String> defaultOptions = <String>[
    'Once daily',
    'Twice daily',
    '3× daily',
  ];

  final String selected;
  final ValueChanged<String> onChanged;
  final List<String> options;
  final bool enabled;

  static String _keySlug(String option) =>
      option.toLowerCase().replaceAll('×', 'x').replaceAll(' ', '_');

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('medication_frequency_selector'),
      padding: const EdgeInsets.all(AppSpacing.xxs),
      decoration: BoxDecoration(
        color: colors.borderSubtle,
        borderRadius: BorderRadius.circular(AppRadius.sm + 2),
      ),
      child: Row(
        children: [
          for (var i = 0; i < options.length; i++) ...[
            if (i > 0) const SizedBox(width: AppSpacing.xxs),
            Expanded(
              child: _FrequencyChip(
                key: Key('medication_frequency_${_keySlug(options[i])}'),
                label: options[i],
                isSelected: options[i] == selected,
                enabled: enabled,
                onTap: () => onChanged(options[i]),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _FrequencyChip extends StatelessWidget {
  const _FrequencyChip({
    super.key,
    required this.label,
    required this.isSelected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: enabled ? onTap : null,
        borderRadius: BorderRadius.circular(AppRadius.sm - 1),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.xxs,
            vertical: AppSpacing.xs + 1,
          ),
          decoration: BoxDecoration(
            color: isSelected ? colors.bgSurface : Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: AppSpacing.sm,
                      offset: const Offset(0, AppSpacing.xxs),
                    ),
                  ]
                : null,
          ),
          alignment: Alignment.center,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              label,
              maxLines: 1,
              style: AppTextStyles.captionStrong.copyWith(
                color: isSelected ? colors.textPrimary : colors.textTertiary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
