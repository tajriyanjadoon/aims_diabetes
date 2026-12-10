import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Reusable 52px form field that opens a themed modal bottom sheet to pick one
/// option from [options] (used for Gender and Diabetes type on Edit Profile).
///
/// Matches the visual styling of [AppTextField] (12px radius, 1.5px border,
/// label above) so it aligns cleanly side-by-side with text inputs.
class ProfilePickerField extends StatelessWidget {
  const ProfilePickerField({
    super.key,
    required this.label,
    required this.sheetTitle,
    required this.options,
    required this.selectedValue,
    required this.onChanged,
    this.placeholder = 'Select',
    this.enabled = true,
    this.fieldKey,
  });

  final String label;
  final String sheetTitle;
  final List<String> options;
  final String? selectedValue;
  final ValueChanged<String> onChanged;
  final String placeholder;
  final bool enabled;
  final Key? fieldKey;

  Future<void> _openSheet(BuildContext context) async {
    FocusScope.of(context).unfocus();

    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        final colors = sheetContext.appColors;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: colors.borderDefault,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  sheetTitle,
                  style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.borderSubtle,
                    ),
                  _PickerOptionTile(
                    label: options[i],
                    isSelected: options[i] == selectedValue,
                    onTap: () => Navigator.of(sheetContext).pop(options[i]),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (picked != null) {
      onChanged(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final hasValue = selectedValue != null && selectedValue!.trim().isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: AppTextStyles.labelStrong.copyWith(
            color: colors.textSecondary,
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        Material(
          color: enabled ? colors.bgSurfaceAlt : colors.bgSurface,
          borderRadius: BorderRadius.circular(AppRadius.sm),
          child: InkWell(
            key: fieldKey,
            onTap: enabled ? () => _openSheet(context) : null,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: Container(
              height: 52,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.sm),
                border: Border.all(
                  color: colors.borderDefault,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      hasValue ? selectedValue! : placeholder,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodyDefault.copyWith(
                        color: hasValue
                            ? colors.textPrimary
                            : colors.textTertiary,
                      ),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.xxs),
                  Icon(
                    Icons.keyboard_arrow_down_rounded,
                    size: 20,
                    color: colors.textTertiary,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _PickerOptionTile extends StatelessWidget {
  const _PickerOptionTile({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          vertical: AppSpacing.md,
          horizontal: AppSpacing.xs,
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: (isSelected
                        ? AppTextStyles.labelStrong
                        : AppTextStyles.bodyDefault)
                    .copyWith(
                  color: isSelected ? colors.textBrand : colors.textPrimary,
                ),
              ),
            ),
            if (isSelected)
              Icon(
                Icons.check_rounded,
                size: 20,
                color: colors.textBrand,
              ),
          ],
        ),
      ),
    );
  }
}
