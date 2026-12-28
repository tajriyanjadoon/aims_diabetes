import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/exercise_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/exercise/exercise_log_tile.dart';
import '../../widgets/exercise/exercise_summary_card.dart';
import '../../widgets/exercise/exercise_weekly_chart.dart';
import 'exercise_history_screen.dart';
import 'log_workout_screen.dart';

/// Exercise Tracking screen (Figma `08 · Exercise Tracking`, node `51:343`).
///
/// Displays today's active-minutes progress card, the 7-day "This week" bar
/// chart, today's grouped activity list with loading/error/empty states,
/// pull-to-refresh, and "+ Log workout" navigation to [LogWorkoutScreen].
class ExerciseScreen extends StatefulWidget {
  const ExerciseScreen({super.key});

  @override
  State<ExerciseScreen> createState() => _ExerciseScreenState();
}

class _ExerciseScreenState extends State<ExerciseScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExerciseProvider>().loadToday();
    });
  }

  Future<void> _openLogWorkout(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const LogWorkoutScreen(),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<ExerciseProvider>().loadToday(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final provider = context.watch<ExerciseProvider>();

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
            _ExerciseAppBar(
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
              _StickyLogWorkoutBar(
                onLogPressed: () => _openLogWorkout(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ExerciseProvider provider,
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
        onRetry: () =>
            context.read<ExerciseProvider>().loadToday(refresh: true),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.monitor_heart_outlined,
          color: colors.successText,
          size: 32,
        ),
        title: 'No workouts logged yet',
        message:
            'Start logging your daily workouts to track your active minutes.',
        buttonLabel: '+ Log workout',
        onPressed: () => _openLogWorkout(context),
      );
    }

    final logs = provider.todayLogs;
    final summary = provider.summary;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<ExerciseProvider>().loadToday(refresh: true),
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
            ExerciseSummaryCard(summary: summary),
            const SizedBox(height: AppSpacing.md),

            ExerciseWeeklyChart(weeklySeries: summary.weeklySeries),
            const SizedBox(height: AppSpacing.lg),

            // ── Today's Activity Header ─────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    "Today's activity",
                    style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                  ),
                ),
                InkWell(
                  key: const Key('exercise_see_all_button'),
                  onTap: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const ExerciseHistoryScreen(),
                      ),
                    );
                  },
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.xxs,
                      vertical: AppSpacing.xxs,
                    ),
                    child: Text(
                      'See all',
                      style: AppTextStyles.labelStrong.copyWith(
                        color: colors.textBrand,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── Grouped Activity List Card ──────────────────────────────────
            Container(
              key: const Key('exercise_today_logs_card'),
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.md,
                vertical: AppSpacing.xxs,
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
              child: ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: logs.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  thickness: 1,
                  color: colors.borderSubtle,
                ),
                itemBuilder: (context, index) {
                  final log = logs[index];
                  return ExerciseLogTile(
                    log: log,
                    onDelete: () => confirmAndDeleteExerciseEntry(context, log),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ExerciseAppBar extends StatelessWidget {
  const _ExerciseAppBar({required this.onBack});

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
              key: const Key('exercise_back_button'),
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
              'Exercise',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('exercise_today_pill'),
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

class _StickyLogWorkoutBar extends StatelessWidget {
  const _StickyLogWorkoutBar({required this.onLogPressed});

  final VoidCallback onLogPressed;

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
            key: const Key('exercise_log_workout_button'),
            text: '+ Log workout',
            onPressed: onLogPressed,
          ),
        ),
      ),
    );
  }
}
