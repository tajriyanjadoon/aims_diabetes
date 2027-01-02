import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/water_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/water/water_log_tile.dart';
import '../../widgets/water/water_progress_card.dart';
import '../../widgets/water/water_quick_add_row.dart';
import 'add_water_screen.dart';

/// Water Intake tracking screen (Figma `09 · Water Intake`, node `52:146`).
///
/// Task 3a builds the screen shell, app bar, loading/error/empty/populated
/// states, hero `WaterProgressCard`, grouped "Today's intake" log list,
/// pull-to-refresh, and sticky "+ Add water" bar. The quick-add row is added
/// in Task 3b and the Add Water screen is wired in Task 4.
class WaterScreen extends StatefulWidget {
  const WaterScreen({super.key});

  @override
  State<WaterScreen> createState() => _WaterScreenState();
}

class _WaterScreenState extends State<WaterScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<WaterProvider>().loadToday();
    });
  }

  Future<void> _openAddWater(
    BuildContext context, {
    bool customMode = false,
  }) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => AddWaterScreen(initialCustomMode: customMode),
      ),
    );
    if (!context.mounted) return;
    if (saved == true) {
      await context.read<WaterProvider>().loadToday(refresh: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final provider = context.watch<WaterProvider>();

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
            _WaterAppBar(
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
              _StickyAddWaterBar(
                onAddPressed: () => _openAddWater(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required WaterProvider provider,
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
        onRetry: () => context.read<WaterProvider>().loadToday(refresh: true),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.water_drop_outlined,
          color: colors.infoText,
          size: 32,
        ),
        title: 'No water logged yet',
        message:
            'Start logging your daily water intake to track progress toward your goal.',
        buttonLabel: '+ Add water',
        onPressed: () => _openAddWater(context),
      );
    }

    final logs = provider.todayLogs;
    final summary = provider.summary;
    final logsLabel = logs.length == 1 ? '1 log' : '${logs.length} logs';

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () => context.read<WaterProvider>().loadToday(refresh: true),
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
            WaterProgressCard(summary: summary),
            const SizedBox(height: AppSpacing.md),

            WaterQuickAddRow(
              onCustomTap: () => _openAddWater(context, customMode: true),
            ),
            const SizedBox(height: AppSpacing.lg),

            // ── Today's Intake Header ───────────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: Text(
                    "Today's intake",
                    style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                  ),
                ),
                Text(
                  logsLabel,
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),

            // ── Grouped Intake List Card ────────────────────────────────────
            Container(
              key: const Key('water_today_logs_card'),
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
                  return WaterLogTile(
                    log: log,
                    onDelete: () => confirmAndDeleteWaterEntry(context, log),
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

class _WaterAppBar extends StatelessWidget {
  const _WaterAppBar({required this.onBack});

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
              key: const Key('water_back_button'),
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
              'Water Intake',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('water_today_pill'),
            label: 'Today',
            type: StatusPillType.info,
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

class _StickyAddWaterBar extends StatelessWidget {
  const _StickyAddWaterBar({required this.onAddPressed});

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
            key: const Key('water_add_button'),
            text: '+ Add water',
            onPressed: onAddPressed,
          ),
        ),
      ),
    );
  }
}
