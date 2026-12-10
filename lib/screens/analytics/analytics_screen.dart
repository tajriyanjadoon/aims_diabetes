import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/analytics_model.dart';
import '../../providers/analytics_provider.dart';
import '../../widgets/analytics/analytics_glucose_trend_card.dart';
import '../../widgets/analytics/analytics_metric_grid.dart';
import '../../widgets/analytics/analytics_tir_card.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';

/// Analytics & Reports screen matching Figma `13 · Analytics & Reports` (`53:256`).
///
/// Displays a period selector pill (`This week` / `This month` / `3 months`),
/// a 2×2 KPI metric grid, a pure-`CustomPainter` glucose trend line/area chart,
/// a proportional Time-in-Range bar + legend, pull-to-refresh, and a sticky
/// `"Download report (PDF)"` CTA with an honest offline demo notice.
class AnalyticsScreen extends StatefulWidget {
  const AnalyticsScreen({super.key});

  @override
  State<AnalyticsScreen> createState() => _AnalyticsScreenState();
}

class _AnalyticsScreenState extends State<AnalyticsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadAnalytics();
    });
  }

  void _loadAnalytics({bool refresh = false}) {
    try {
      context.read<AnalyticsProvider>().loadInitial(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to mount without AnalyticsProvider.
    }
  }

  Future<void> _handleRefresh() async {
    try {
      await context.read<AnalyticsProvider>().loadInitial(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to mount without AnalyticsProvider.
    }
  }

  void _onDownloadPdfPressed(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text("PDF export isn't available in this demo."),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  Future<void> _showPeriodPicker(
    BuildContext context,
    AnalyticsProvider provider,
  ) async {
    final colors = context.appColors;
    final selected = await showModalBottomSheet<AnalyticsPeriod>(
      context: context,
      backgroundColor: colors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        final sheetColors = sheetContext.appColors;
        return SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Select period',
                  style: AppTextStyles.h3.copyWith(
                    color: sheetColors.textPrimary,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (final period in AnalyticsPeriod.values)
                  ListTile(
                    key: Key('analytics_period_option_${period.key}'),
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      period.label,
                      style: AppTextStyles.bodyLarge.copyWith(
                        color: period == provider.selectedPeriod
                            ? sheetColors.textBrand
                            : sheetColors.textPrimary,
                        fontWeight: period == provider.selectedPeriod
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    trailing: period == provider.selectedPeriod
                        ? Icon(
                            Icons.check_rounded,
                            color: sheetColors.textBrand,
                          )
                        : null,
                    onTap: () => Navigator.of(sheetContext).pop(period),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (selected != null && mounted) {
      await provider.selectPeriod(selected);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    AnalyticsProvider? provider;
    try {
      provider = context.watch<AnalyticsProvider>();
    } on ProviderNotFoundException catch (_) {
      provider = null;
    }

    final summary = provider?.summary;
    final showInitialLoading = provider != null &&
        provider.isLoading &&
        !provider.hasLoaded &&
        summary == null;
    final showError =
        provider != null && provider.errorMessage != null && summary == null;
    final showEmpty = !showInitialLoading &&
        !showError &&
        (provider == null || summary == null || summary.isEmpty);
    final showPopulated = !showInitialLoading && !showError && !showEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: !showPopulated,
        child: Column(
          children: [
            _AnalyticsAppBar(
              periodLabel: provider?.selectedPeriod.label,
              onBack: () => Navigator.of(context).maybePop(),
              onPeriodTap: provider != null
                  ? () => _showPeriodPicker(context, provider!)
                  : null,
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
              _StickyActionBar(
                onDownloadPressed: () => _onDownloadPdfPressed(context),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required AnalyticsProvider? provider,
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

    if (showError && provider != null) {
      return ErrorState(
        message: provider.errorMessage!,
        onRetry: () => _loadAnalytics(refresh: true),
      );
    }

    final summary = provider?.summary;
    if (showEmpty || summary == null) {
      return EmptyState(
        icon: Icon(
          Icons.insights_outlined,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'No analytics data yet',
        message:
            'Start logging your glucose, meals, and activity to view your insights here.',
      );
    }

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: _handleRefresh,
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
            AnalyticsMetricGrid(summary: summary),
            const SizedBox(height: AppSpacing.md),
            AnalyticsGlucoseTrendCard(summary: summary),
            const SizedBox(height: AppSpacing.md),
            AnalyticsTirCard(summary: summary),
          ],
        ),
      ),
    );
  }
}

class _AnalyticsAppBar extends StatelessWidget {
  const _AnalyticsAppBar({
    required this.periodLabel,
    required this.onBack,
    required this.onPeriodTap,
  });

  final String? periodLabel;
  final VoidCallback onBack;
  final VoidCallback? onPeriodTap;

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
              key: const Key('analytics_back_button'),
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
              'Analytics',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          if (periodLabel != null)
            InkWell(
              key: const Key('analytics_period_pill'),
              onTap: onPeriodTap,
              borderRadius: BorderRadius.circular(AppRadius.full),
              child: StatusPill(
                label: periodLabel!,
                type: StatusPillType.brand,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: AppSpacing.xs - 1,
                ),
              ),
            )
          else
            const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _StickyActionBar extends StatelessWidget {
  const _StickyActionBar({required this.onDownloadPressed});

  final VoidCallback onDownloadPressed;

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
            key: const Key('analytics_download_pdf_button'),
            text: 'Download report (PDF)',
            onPressed: onDownloadPressed,
          ),
        ),
      ),
    );
  }
}
