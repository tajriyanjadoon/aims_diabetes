import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/meal_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/meals/meal_log_card.dart';
import '../../widgets/meals/meal_nutrition_card.dart';
import 'add_meal_screen.dart';

/// Meal Tracking screen (Figma `07 · Meal Tracking`, node `51:248`).
///
/// Displays today's computed nutrition summary (`MealNutritionCard`), today's
/// logged meals (`MealLogCard` list), loading/error/empty states,
/// pull-to-refresh, and "+ Add meal" navigation to [AddMealScreen].
class MealScreen extends StatefulWidget {
  const MealScreen({super.key});

  @override
  State<MealScreen> createState() => _MealScreenState();
}

class _MealScreenState extends State<MealScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<MealProvider>().loadToday();
    });
  }

  Future<void> _openAddMeal(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddMealScreen(),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<MealProvider>().loadToday(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final provider = context.watch<MealProvider>();

    final showInitialLoading =
        provider.isLoading && !provider.hasLoaded && provider.isEmpty;
    final showError = provider.errorMessage != null && provider.isEmpty;
    final showEmpty = !showInitialLoading && !showError && provider.isEmpty;
    final showPopulated = !showInitialLoading && !showError && !showEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !showPopulated,
        child: Column(
          children: [
            _MealAppBar(
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                showInitialLoading: showInitialLoading,
                showError: showError,
                showEmpty: showEmpty,
              ),
            ),
            if (showPopulated)
              _StickyAddMealBar(
                onAddPressed: () => _openAddMeal(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required MealProvider provider,
    required bool showInitialLoading,
    required bool showError,
    required bool showEmpty,
  }) {
    final colors = context.appColors;

    if (showInitialLoading) {
      return const SkeletonLoader(
        itemCount: 4,
        padding: EdgeInsets.all(AppSpacing.lg),
      );
    }

    if (showError) {
      return ErrorState(
        message: provider.errorMessage!,
        onRetry: () => context.read<MealProvider>().loadToday(refresh: true),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.restaurant_outlined,
          color: colors.warningFill,
          size: 32,
        ),
        title: 'No meals logged yet',
        message:
            'Start logging your daily meals to track calories and carbohydrates.',
        buttonLabel: '+ Add meal',
        onPressed: () => _openAddMeal(context),
      );
    }

    final meals = provider.todayMeals;
    final summary = provider.summary;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () => context.read<MealProvider>().loadToday(refresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            MealNutritionCard(summary: summary),
            const SizedBox(height: AppSpacing.lg),

            // ── Today's Meals Header ────────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Expanded(
                  child: Text(
                    "Today's meals",
                    style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                  ),
                ),
                Text(
                  '${summary.mealsCount} logged',
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── Individual Meal Cards ───────────────────────────────────────
            ListView.separated(
              key: const Key('meal_today_list'),
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: meals.length,
              separatorBuilder: (context, index) =>
                  const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final meal = meals[index];
                return MealLogCard(
                  meal: meal,
                  onDelete: () => confirmAndDeleteMealEntry(context, meal),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _MealAppBar extends StatelessWidget {
  const _MealAppBar({required this.onBack});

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
              key: const Key('meal_back_button'),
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
              'Meals',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('meal_today_pill'),
            label: 'Today',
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

class _StickyAddMealBar extends StatelessWidget {
  const _StickyAddMealBar({required this.onAddPressed});

  final VoidCallback onAddPressed;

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
          child: PrimaryButton(
            key: const Key('meal_add_button'),
            text: '+ Add meal',
            onPressed: onAddPressed,
          ),
        ),
      ),
    );
  }
}
