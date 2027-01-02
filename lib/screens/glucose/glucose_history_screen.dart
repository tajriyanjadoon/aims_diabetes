import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/glucose_model.dart';
import '../../providers/glucose_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/glucose/glucose_reading_tile.dart';

/// Full chronological blood glucose history screen opened from `GlucoseScreen`'s
/// "See all" link.
///
/// Reuses [GlucoseProvider.readings] and [GlucoseReadingTile], grouping entries
/// by local calendar day (`Today`, `Yesterday`, `Nov 28`…).
class GlucoseHistoryScreen extends StatefulWidget {
  const GlucoseHistoryScreen({super.key});

  @override
  State<GlucoseHistoryScreen> createState() => _GlucoseHistoryScreenState();
}

class _GlucoseHistoryScreenState extends State<GlucoseHistoryScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<GlucoseProvider>().loadReadings();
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

  List<({String label, List<GlucoseLog> items})> _groupByDay(
    List<GlucoseLog> readings,
  ) {
    final now = DateTime.now().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final groups = <DateTime, List<GlucoseLog>>{};

    for (final reading in readings) {
      final local = reading.recordedAt.toLocal();
      final day = DateTime(local.year, local.month, local.day);
      groups.putIfAbsent(day, () => <GlucoseLog>[]).add(reading);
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
    final provider = context.watch<GlucoseProvider>();
    final readings = provider.readings;

    final showInitialLoading =
        provider.isLoading && !provider.hasLoaded && readings.isEmpty;
    final showError = provider.errorMessage != null && readings.isEmpty;
    final showEmpty = !showInitialLoading && !showError && readings.isEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _HistoryAppBar(
              backKey: const Key('glucose_history_back_button'),
              title: 'All Readings',
              countLabel: readings.length == 1
                  ? '1 reading'
                  : '${readings.length} readings',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                provider: provider,
                readings: readings,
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
    required GlucoseProvider provider,
    required List<GlucoseLog> readings,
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
            context.read<GlucoseProvider>().loadReadings(refresh: true),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.water_drop_outlined,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'No readings yet',
        message:
            'Your logged blood glucose readings will appear here grouped by day.',
      );
    }

    final grouped = _groupByDay(readings);

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<GlucoseProvider>().loadReadings(refresh: true),
      child: ListView.builder(
        key: const Key('glucose_history_list'),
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
                      final reading = group.items[idx];
                      return GlucoseReadingTile(
                        reading: reading,
                        onDelete: () =>
                            confirmAndDeleteGlucoseReading(context, reading),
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

class _HistoryAppBar extends StatelessWidget {
  const _HistoryAppBar({
    required this.backKey,
    required this.title,
    required this.countLabel,
    required this.onBack,
  });

  final Key backKey;
  final String title;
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
              key: backKey,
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
              title,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          StatusPill(
            key: const Key('glucose_history_count_pill'),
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
