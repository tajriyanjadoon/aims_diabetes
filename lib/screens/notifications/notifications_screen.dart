import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/notification_model.dart';
import '../../providers/notification_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/notifications/notification_tile.dart';
import '../analytics/analytics_screen.dart';
import '../glucose/glucose_screen.dart';
import '../medication/medication_screen.dart';
import '../risk_assessment/risk_assessment_screen.dart';
import '../water/water_screen.dart';

/// Notifications screen matching Figma `16 · Notifications` (`54:388`).
///
/// Groups notifications into `TODAY` and `EARLIER` sections, supports
/// pull-to-refresh, `"Mark all"`, and tapping an item to mark it read and
/// navigate to its related module screen.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadNotifications();
    });
  }

  void _loadNotifications({bool refresh = false}) {
    try {
      context.read<NotificationProvider>().loadInitial(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to mount without NotificationProvider.
    }
  }

  Future<void> _handleRefresh() async {
    try {
      await context.read<NotificationProvider>().loadInitial(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to mount without NotificationProvider.
    }
  }

  Future<void> _onTileTap(
    BuildContext context,
    NotificationProvider provider,
    NotificationItem item,
  ) async {
    if (!item.isRead) {
      await provider.markRead(item.id);
    }
    if (!context.mounted) return;

    final Widget destination = switch (item.category) {
      NotificationCategory.medication => const MedicationScreen(),
      NotificationCategory.water => const WaterScreen(),
      NotificationCategory.glucose => const GlucoseScreen(),
      NotificationCategory.risk => const RiskAssessmentScreen(),
      NotificationCategory.insight => const AnalyticsScreen(),
    };

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(builder: (_) => destination),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    NotificationProvider? provider;
    try {
      provider = context.watch<NotificationProvider>();
    } on ProviderNotFoundException catch (_) {
      provider = null;
    }

    final showInitialLoading = provider != null &&
        provider.isLoading &&
        !provider.hasLoaded &&
        provider.isEmpty;
    final showError =
        provider != null && provider.errorMessage != null && provider.isEmpty;
    final showEmpty = !showInitialLoading &&
        !showError &&
        (provider == null || provider.isEmpty);
    final canMarkAll =
        provider != null && provider.hasUnread && !provider.isUpdating;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _NotificationsAppBar(
              canMarkAll: canMarkAll,
              onBack: () => Navigator.of(context).maybePop(),
              onMarkAll: canMarkAll
                  ? () => provider!.markAllRead()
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
          ],
        ),
      ),
    );
  }

  Widget _buildBody({
    required BuildContext context,
    required NotificationProvider? provider,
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
        onRetry: () => _loadNotifications(refresh: true),
      );
    }

    if (showEmpty || provider == null) {
      return EmptyState(
        icon: Icon(
          Icons.notifications_none_rounded,
          color: colors.textBrand,
          size: 32,
        ),
        title: 'No notifications yet',
        message:
            'Reminders and updates about your health tracking will appear here.',
      );
    }

    final today = provider.todayItems;
    final earlier = provider.earlierItems;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: _handleRefresh,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xxl,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (today.isNotEmpty) ...[
              Text(
                'TODAY',
                key: const Key('notifications_section_today'),
                style: AppTextStyles.overline.copyWith(
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < today.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.xs + 2),
                NotificationTile(
                  key: Key('notification_tile_${today[i].id}'),
                  item: today[i],
                  onTap: () => _onTileTap(context, provider, today[i]),
                  onDelete: () =>
                      confirmAndDeleteNotification(context, today[i]),
                ),
              ],
            ],
            if (today.isNotEmpty && earlier.isNotEmpty)
              const SizedBox(height: AppSpacing.md),
            if (earlier.isNotEmpty) ...[
              Text(
                'EARLIER',
                key: const Key('notifications_section_earlier'),
                style: AppTextStyles.overline.copyWith(
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              for (var i = 0; i < earlier.length; i++) ...[
                if (i > 0) const SizedBox(height: AppSpacing.xs + 2),
                NotificationTile(
                  key: Key('notification_tile_${earlier[i].id}'),
                  item: earlier[i],
                  onTap: () => _onTileTap(context, provider, earlier[i]),
                  onDelete: () =>
                      confirmAndDeleteNotification(context, earlier[i]),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

class _NotificationsAppBar extends StatelessWidget {
  const _NotificationsAppBar({
    required this.canMarkAll,
    required this.onBack,
    required this.onMarkAll,
  });

  final bool canMarkAll;
  final VoidCallback onBack;
  final VoidCallback? onMarkAll;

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
              key: const Key('notifications_back_button'),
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
              'Notifications',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          InkWell(
            key: const Key('notifications_mark_all_button'),
            onTap: onMarkAll,
            borderRadius: BorderRadius.circular(AppRadius.xs),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.xxs,
                vertical: AppSpacing.xs,
              ),
              child: Text(
                'Mark all',
                style: AppTextStyles.labelButton.copyWith(
                  color: canMarkAll ? colors.textBrand : colors.textTertiary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
