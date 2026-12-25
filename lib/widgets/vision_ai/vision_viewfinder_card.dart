import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/vision_provider.dart';
import '../common/state_views.dart';
import '../common/status_pill.dart';

/// Mock camera viewfinder / analyzing / analyzed preview card (`200px` tall,
/// `AppRadius.xl`) for Figma `11 · Vision AI` (`52:342`).
///
/// Offline demo widget — uses zero camera or ML packages.
class VisionViewfinderCard extends StatelessWidget {
  const VisionViewfinderCard({
    super.key,
    required this.status,
    this.onScanAgain,
  });

  final VisionScanStatus status;
  final VoidCallback? onScanAgain;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return switch (status) {
      VisionScanStatus.idle || VisionScanStatus.error => Container(
          key: const Key('vision_viewfinder_idle'),
          height: 200,
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.lg),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: colors.borderDefault, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: colors.textPrimary.withValues(alpha: 0.05),
                blurRadius: AppSpacing.md,
                offset: const Offset(0, AppSpacing.xxs),
              ),
            ],
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                width: 52,
                height: 52,
                decoration: BoxDecoration(
                  color: colors.bgPrimarySubtle,
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(
                  Icons.camera_alt_outlined,
                  color: colors.textBrand,
                  size: 26,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'Position your meal in frame',
                textAlign: TextAlign.center,
                style: AppTextStyles.titleCard.copyWith(
                  color: colors.textPrimary,
                ),
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                'Offline demo — tap Scan to analyze a sample meal',
                textAlign: TextAlign.center,
                style: AppTextStyles.captionDefault.copyWith(
                  color: colors.textTertiary,
                ),
              ),
            ],
          ),
        ),
      VisionScanStatus.scanning => Container(
          key: const Key('vision_viewfinder_scanning'),
          height: 200,
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.md),
          decoration: BoxDecoration(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.xl),
            border: Border.all(color: colors.borderBrand, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              StatusPill(
                key: const Key('vision_analyzing_pill'),
                label: 'Analyzing…',
                type: StatusPillType.brand,
                icon: Icon(
                  Icons.auto_awesome_outlined,
                  size: 14,
                  color: colors.textBrand,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              const SkeletonLoader(
                itemCount: 1,
                itemHeight: 72,
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.sm),
              ),
            ],
          ),
        ),
      VisionScanStatus.result => Container(
          key: const Key('vision_viewfinder_analyzed'),
          height: 200,
          width: double.infinity,
          padding: const EdgeInsets.all(AppSpacing.sm),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                colors.successFill.withValues(alpha: 0.72),
                colors.successFill,
              ],
            ),
            borderRadius: BorderRadius.circular(AppRadius.xl),
          ),
          child: Stack(
            children: [
              Center(
                child: Icon(
                  Icons.restaurant_rounded,
                  size: 64,
                  color: colors.textOnPrimary.withValues(alpha: 0.25),
                ),
              ),
              Align(
                alignment: Alignment.topRight,
                child: Container(
                  key: const Key('vision_analyzed_pill'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: AppSpacing.xxs + 2,
                  ),
                  decoration: BoxDecoration(
                    color: colors.bgSurface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.auto_awesome_outlined,
                        size: 14,
                        color: colors.textBrand,
                      ),
                      const SizedBox(width: 5),
                      Text(
                        'Analyzed',
                        style: AppTextStyles.captionStrong.copyWith(
                          color: colors.textBrand,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (onScanAgain != null)
                Align(
                  alignment: Alignment.bottomRight,
                  child: Material(
                    color: colors.bgSurface.withValues(alpha: 0.92),
                    borderRadius: BorderRadius.circular(AppRadius.full),
                    child: InkWell(
                      key: const Key('vision_scan_again_button'),
                      onTap: onScanAgain,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.sm,
                          vertical: AppSpacing.xxs + 2,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.refresh_rounded,
                              size: 14,
                              color: colors.textPrimary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              'Scan again',
                              style: AppTextStyles.captionStrong.copyWith(
                                color: colors.textPrimary,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
    };
  }
}
