import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/exercise_model.dart';
import '../../providers/exercise_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/exercise/exercise_log_tile.dart';

/// Full chronological workout history screen opened from `ExerciseScreen`'s
/// "See all" link.
///
/// Reuses [ExerciseProvider.recentLogs] and [ExerciseLogTile], grouping
/// workouts by local calendar day (`Today`, `Yesterday`, `Nov 28`…).
class ExerciseHistoryScreen extends StatefulWidget {
  const ExerciseHistoryScreen({super.key});

  @override
  State<ExerciseHistoryScreen> createState() => _ExerciseHistoryScreenState();
}

class _ExerciseHistoryScreenState extends State<ExerciseHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ExerciseProvider>().loadToday();
    });
  }

  static String _dayHeaderLabel(DateTime localDate, DateTime today) {
    final diffDays = today.difference(localDate).inDays;
    if (diffDays == 0) return 'Today';
    if (diffDays == 1) return 'Yesterday';

    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return '${months[localDate.month - 1]} ${localDate.day}';
  }

  List<({String label, List<ExerciseLog> items})> _groupByDay(
    List<ExerciseLog> logs,
  ) {
    final now = DateTime.now().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final groups = <DateTime, List<ExerciseLog>>{};

    for (final log in logs) {
      final local = log.performedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      groups.putIfAbsent(day, () => <ExerciseLog>[]).add(log);
    }

    final sortedDays = groups.keys.toList()..sort((a, b) => b.compareTo(a));
    return sortedDays
        .map(
          (day) => (
            label: _dayHeaderLabel(day, today),
            items: groups[day]!,
          ),
        )
        .toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final provider = context.watch<ExerciseProvider>();
    final logs = provider.recentLogs;

    final showInitialLoading =
        provider.isLoading && !provider.hasLoaded && logs.isEmpty;
    final showError = provider.errorMessage != null && logs.isEmpty;
    final showEmpty = !showInitialLoading && !showError && logs.isEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _ExerciseHistoryAppBar(
              countLabel: logs.length == 1
                  ? '1 workout'
                  : '${logs.length} workouts',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                logs: logs,
                showInitialLoading: showInitialLoading,
                showError: showError,
                showEmpty: showEmpty,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required ExerciseProvider provider,
    required List<ExerciseLog> logs,
    required bool showInitialLoading,
    required bool showError,
    required bool showEmpty,
  }) {
    final colors = context.appColors;

    if (showInitialLoading) {
      return const SkeletonLoader(
        itemCount: 5,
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
            'Your logged workouts will appear here grouped by day.',
      );
    }

    final grouped = _groupByDay(logs);

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<ExerciseProvider>().loadToday(refresh: true),
      child: ListView.builder(
        key: const Key('exercise_history_list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        itemCount: grouped.length,
        itemBuilder: (context, index) {
          final group = grouped[index];
          return Padding(
            padding: EdgeInsets.only(
              bottom: index == grouped.length - 1 ? 0 : AppSpacing.lg,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.xs),
                  child: Text(
                    group.label,
                    style: AppTextStyles.captionStrong.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ),
                Container(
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
                    itemCount: group.items.length,
                    separatorBuilder: (context, idx) => Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.borderSubtle,
                    ),
                    itemBuilder: (context, idx) {
                      final log = group.items[idx];
                      return ExerciseLogTile(
                        log: log,
                        onDelete: () =>
                            confirmAndDeleteExerciseEntry(context, log),
                      );
                    },
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ExerciseHistoryAppBar extends StatelessWidget {
  const _ExerciseHistoryAppBar({
    required this.countLabel,
    required this.onBack,
  });

  final String countLabel;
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
              key: const Key('exercise_history_back_button'),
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
              'Workout History',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          StatusPill(
            key: const Key('exercise_history_count_pill'),
            label: countLabel,
            type: StatusPillType.brand,
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.sm,
              vertical: AppSpacing.xs - 1,
            ),
          ),
        ],
      ),
    );
  }
}
