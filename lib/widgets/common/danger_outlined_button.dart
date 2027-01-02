import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

/// Reusable full-width outlined danger action button for AIMS-Diabetes
/// (e.g. `"Log out"` on Profile and Settings screens).
///
/// Matches Figma `Button` ghost/danger styling: 52px height, `AppRadius.md`
/// corner radius, surface background, subtle default border, and `dangerText`
/// foreground label.
class DangerOutlinedButton extends StatelessWidget {
  const DangerOutlinedButton({
    super.key,
    required this.text,
    this.onPressed,
    this.isLoading = false,
    this.height = 52.0,
    this.width = double.infinity,
  });

  final String text;
  final VoidCallback? onPressed;
  final bool isLoading;
  final double height;
  final double? width;

  bool get _canPress => !isLoading && onPressed != null;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SizedBox(
      width: width,
      height: height,
      child: OutlinedButton(
        onPressed: _canPress ? onPressed : null,
        style: OutlinedButton.styleFrom(
          backgroundColor: colors.bgSurface,
          foregroundColor: colors.dangerText,
          disabledForegroundColor: colors.dangerText.withValues(alpha: 0.5),
          elevation: 0,
          side: BorderSide(
            color: colors.borderDefault,
            width: 1.5,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xl),
        ),
        child: isLoading
            ? SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(
                  strokeWidth: 2.5,
                  valueColor: AlwaysStoppedAnimation<Color>(colors.dangerText),
                ),
              )
            : Text(
                text,
                style: AppTextStyles.labelButton.copyWith(
                  color: colors.dangerText,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
      ),
    );
  }
}
