import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/glucose_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/glucose/current_reading_card.dart';
import '../../widgets/glucose/glucose_reading_tile.dart';
import '../../widgets/glucose/glucose_stats_row.dart';
import '../../widgets/glucose/glucose_trend_chart.dart';
import 'add_glucose_reading_screen.dart';
import 'glucose_history_screen.dart';

/// Blood Glucose Tracking screen (Figma `06 · Glucose Tracking`, node `51:130`).
///
/// Task 3a implements the screen shell, app bar, loading/error/empty/populated
/// state handling, the grouped "Recent readings" list, pull-to-refresh, and the
/// sticky bottom "+ Add reading" action bar. Current reading card, stat tiles,
/// and 7-day trend chart are added in Tasks 3b and 3c.
class GlucoseScreen extends StatefulWidget {
  const GlucoseScreen({super.key});

  @override
  State<GlucoseScreen> createState() => _GlucoseScreenState();
}

class _GlucoseScreenState extends State<GlucoseScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<GlucoseProvider>().loadReadings();
    });
  }

  Future<void> _openAddReading(BuildContext context) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => const AddGlucoseReadingScreen(),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<GlucoseProvider>().loadReadings(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final provider = context.watch<GlucoseProvider>();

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
            _GlucoseAppBar(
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
              _StickyAddBar(
                onAddPressed: () => _openAddReading(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required GlucoseProvider provider,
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
            'Start logging your blood glucose and your trends will show up here.',
        buttonLabel: '+ Add first reading',
        onPressed: () => _openAddReading(context),
      );
    }

    final readings = provider.readings;
    final latest = provider.latestReading;
    final summary = provider.summary;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<GlucoseProvider>().loadReadings(refresh: true),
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
            if (latest != null) ...[
              CurrentReadingCard(
                reading: latest,
                targetMin: summary.targetMin,
                targetMax: summary.targetMax,
              ),
              const SizedBox(height: AppSpacing.md),
            ],

            GlucoseTrendChart(summary: summary),
            const SizedBox(height: AppSpacing.md),

            GlucoseStatsRow(summary: summary),
            const SizedBox(height: AppSpacing.lg),

            // ── Recent Readings Section Header ──────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    'Recent readings',
                    style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                  ),
                ),
                InkWell(
                  key: const Key('glucose_see_all_button'),
                  onTap: () {
                    Navigator.of(context).push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const GlucoseHistoryScreen(),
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

            // ── Grouped Recent Readings Card ────────────────────────────────
            Container(
              key: const Key('glucose_recent_readings_card'),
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
                itemCount: readings.length,
                separatorBuilder: (context, index) => Divider(
                  height: 1,
                  thickness: 1,
                  color: colors.borderSubtle,
                ),
                itemBuilder: (context, index) {
                  final reading = readings[index];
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
      ),
    );
  }
}

class _GlucoseAppBar extends StatelessWidget {
  const _GlucoseAppBar({required this.onBack});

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
              key: const Key('glucose_back_button'),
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
              'Glucose',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('glucose_unit_pill'),
            label: 'mg/dL',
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

class _StickyAddBar extends StatelessWidget {
  const _StickyAddBar({required this.onAddPressed});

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
            key: const Key('glucose_add_reading_button'),
            text: '+ Add reading',
            onPressed: onAddPressed,
          ),
        ),
      ),
    );
  }
}
