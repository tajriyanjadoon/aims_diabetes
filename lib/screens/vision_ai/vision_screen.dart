import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/vision_model.dart';
import '../../providers/meal_provider.dart';
import '../../providers/vision_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/vision_ai/vision_glycemic_banner.dart';
import '../../widgets/vision_ai/vision_nutrition_grid.dart';
import '../../widgets/vision_ai/vision_viewfinder_card.dart';

/// Vision AI ("Scan Meal") screen matching Figma `11 · Vision AI` (`52:323`).
///
/// Offline demo flow driven by [VisionProvider.status] (`idle` → `scanning` →
/// `result` / `error`). Starts in `idle` (no auto-scan) and logs detected
/// nutrition directly into [MealProvider.addMeal].
class VisionScreen extends StatelessWidget {
  const VisionScreen({super.key});

  /// Infers a standard meal category from the local hour of [now]:
  /// - `05:00–10:59` → `Breakfast`
  /// - `11:00–15:59` → `Lunch`
  /// - `16:00–20:59` → `Dinner`
  /// - otherwise → `Snack`
  static String inferMealType(DateTime now) {
    final hour = now.toLocal().hour;
    if (hour >= 5 && hour < 11) return 'Breakfast';
    if (hour >= 11 && hour < 16) return 'Lunch';
    if (hour >= 16 && hour < 21) return 'Dinner';
    return 'Snack';
  }

  Future<void> _onAddToMealLog(
    BuildContext context,
    VisionProvider visionProvider,
    VisionScanResult result,
  ) async {
    MealProvider? mealProvider;
    try {
      mealProvider = context.read<MealProvider>();
    } on ProviderNotFoundException catch (_) {
      mealProvider = null;
    }

    if (mealProvider == null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Meal logging is currently unavailable.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      return;
    }

    if (mealProvider.isSaving) return;

    final now = DateTime.now();
    final ok = await mealProvider.addMeal(
      mealType: inferMealType(now),
      foodName: result.foodName,
      carbsG: result.carbsG,
      calories: result.calories,
      proteinG: result.proteinG,
      fatG: result.fatG,
      loggedAt: now,
      notes: 'Logged via Vision AI',
    );

    if (!context.mounted) return;

    if (ok) {
      visionProvider.reset();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Meal added to log'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      Navigator.of(context).pop(true);
    } else {
      final message = mealProvider.errorMessage ??
          'Unable to add meal to log. Please try again.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    VisionProvider? visionProvider;
    try {
      visionProvider = context.watch<VisionProvider>();
    } on ProviderNotFoundException catch (_) {
      visionProvider = null;
    }

    bool isMealSaving = false;
    try {
      isMealSaving = context.select<MealProvider, bool>((p) => p.isSaving);
    } on ProviderNotFoundException catch (_) {
      isMealSaving = false;
    }

    final status = visionProvider?.status ?? VisionScanStatus.idle;
    final result = visionProvider?.result;
    final showStickyBar =
        visionProvider != null && status != VisionScanStatus.error;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !showStickyBar,
        child: Column(
          children: [
            _VisionAppBar(
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                visionProvider: visionProvider,
                status: status,
                result: result,
              ),
            ),
            if (showStickyBar)
              _StickyBottomBar(
                status: status,
                isMealSaving: isMealSaving,
                onScan: () => visionProvider!.scan(),
                onAddToMealLog: result != null
                    ? () => _onAddToMealLog(context, visionProvider!, result)
                    : null,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required VisionProvider? visionProvider,
    required VisionScanStatus status,
    required VisionScanResult? result,
  }) {
    final colors = context.appColors;

    if (visionProvider == null) {
      return EmptyState(
        icon: Icon(
          Icons.camera_alt_outlined,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'Vision AI unavailable',
        message: 'Meal scanning is not available right now.',
        buttonLabel: 'Go back',
        onPressed: () => Navigator.of(context).maybePop(),
      );
    }

    if (status == VisionScanStatus.error) {
      return ErrorState(
        message: visionProvider.errorMessage ??
            'Unable to analyze meal. Please try again.',
        retryLabel: 'Try Again',
        onRetry: () => visionProvider.scan(),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.xl,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          VisionViewfinderCard(
            status: status,
            onScanAgain: status == VisionScanStatus.result
                ? () => visionProvider.scan()
                : null,
          ),
          if (status == VisionScanStatus.result && result != null) ...[
            const SizedBox(height: AppSpacing.md),
            _DetectedFoodCard(result: result),
            const SizedBox(height: AppSpacing.md),
            VisionNutritionGrid(result: result),
            const SizedBox(height: AppSpacing.md),
            VisionGlycemicBanner(
              level: result.glycemicLoad,
              note: result.glycemicNote,
            ),
            const SizedBox(height: AppSpacing.md),
            const _AiEstimateDisclaimer(),
          ],
        ],
      ),
    );
  }
}

class _VisionAppBar extends StatelessWidget {
  const _VisionAppBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: InkWell(
              key: const Key('vision_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  border: Border.all(color: colors.borderSubtle),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colors.textPrimary,
                  size: 24,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Vision AI',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('vision_ai_pill'),
            label: 'AI',
            type: StatusPillType.brand,
            padding: EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs - 1,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetectedFoodCard extends StatelessWidget {
  const _DetectedFoodCard({required this.result});

  final VisionScanResult result;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('vision_detected_food_card'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm + 2,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        border: Border.all(color: colors.borderSubtle),
        boxShadow: [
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
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: colors.successSubtle,
              borderRadius: BorderRadius.circular(AppRadius.sm + 1),
            ),
            child: Icon(
              Icons.restaurant_outlined,
              color: colors.successText,
              size: 24,
            ),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  result.foodName,
                  style: AppTextStyles.titleCard.copyWith(
                    color: colors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  'Detected with ${result.confidencePercent}% confidence',
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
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

class _AiEstimateDisclaimer extends StatelessWidget {
  const _AiEstimateDisclaimer();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('vision_ai_disclaimer'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm - 2,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurfaceAlt,
        borderRadius: BorderRadius.circular(AppRadius.sm),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.auto_awesome_outlined,
            size: 15,
            color: colors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'AI estimate — please verify portion sizes.',
              style: AppTextStyles.captionDefault.copyWith(
                color: colors.textTertiary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StickyBottomBar extends StatelessWidget {
  const _StickyBottomBar({
    required this.status,
    required this.isMealSaving,
    required this.onScan,
    required this.onAddToMealLog,
  });

  final VisionScanStatus status;
  final bool isMealSaving;
  final VoidCallback onScan;
  final VoidCallback? onAddToMealLog;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.md,
          ),
          child: status == VisionScanStatus.result
              ? PrimaryButton(
                  key: const Key('vision_add_meal_button'),
                  text: 'Add to meal log',
                  isLoading: isMealSaving,
                  onPressed: onAddToMealLog,
                )
              : PrimaryButton(
                  key: const Key('vision_scan_button'),
                  text: 'Scan meal',
                  icon: const Icon(Icons.camera_alt_outlined, size: 20),
                  isLoading: status == VisionScanStatus.scanning,
                  onPressed: onScan,
                ),
        ),
      ),
    );
  }
}
