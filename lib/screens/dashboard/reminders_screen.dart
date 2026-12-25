import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/reminders_helper.dart';
import '../../models/dashboard_model.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/dashboard/reminders_card.dart';

/// Full list of active reminders opened from Home's `RemindersCard` "See all"
/// link.
///
/// Shares [buildMergedReminders] and [openReminderDestination] with `HomeScreen`
/// so both views display identical live reminders and category navigation.
class RemindersScreen extends StatefulWidget {
  const RemindersScreen({super.key});

  @override
  State<RemindersScreen> createState() => _RemindersScreenState();
}

class _RemindersScreenState extends State<RemindersScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DashboardProvider>().loadDashboard();
      try {
        context.read<MedicationProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated widget tests to run without MedicationProvider.
      }
      try {
        context.read<MealProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated widget tests to run without MealProvider.
      }
    });
  }

  Future<void> _handleRefresh(BuildContext context) async {
    final dashboardFuture =
        context.read<DashboardProvider>().loadDashboard(refresh: true);
    Future<void>? medicationFuture;
    try {
      medicationFuture =
          context.read<MedicationProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without MedicationProvider.
    }
    Future<void>? mealFuture;
    try {
      mealFuture = context.read<MealProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without MealProvider.
    }
    await Future.wait([
      dashboardFuture,
      ?medicationFuture,
      ?mealFuture,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final dashboard = context.watch<DashboardProvider>();

    MedicationProvider? medicationProvider;
    try {
      medicationProvider = context.watch<MedicationProvider>();
    } on ProviderNotFoundException catch (_) {
      medicationProvider = null;
    }

    MealProvider? mealProvider;
    try {
      mealProvider = context.watch<MealProvider>();
    } on ProviderNotFoundException catch (_) {
      mealProvider = null;
    }

    final showInitialLoading = dashboard.data == null && dashboard.isLoading;
    final showError = dashboard.data == null && dashboard.errorMessage != null;

    final mergedReminders = dashboard.data != null
        ? buildMergedReminders(
            dashboardReminders: dashboard.data!.reminders,
            medicationProvider: medicationProvider,
            mealProvider: mealProvider,
          )
        : const <DashboardReminder>[];

    final showEmpty =
        !showInitialLoading && !showError && mergedReminders.isEmpty;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _RemindersAppBar(
              countLabel: '${mergedReminders.length} active',
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: _buildBody(
                context: context,
                dashboard: dashboard,
                reminders: mergedReminders,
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
    required DashboardProvider dashboard,
    required List<DashboardReminder> reminders,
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
        message: dashboard.errorMessage!,
        onRetry: () => _handleRefresh(context),
      );
    }

    if (showEmpty) {
      return EmptyState(
        icon: Icon(
          Icons.check_circle_outline_rounded,
          color: colors.successText,
          size: 32,
        ),
        title: "You're all caught up",
        message: 'You have no active reminders right now.',
      );
    }

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () => _handleRefresh(context),
      child: SingleChildScrollView(
        key: const Key('reminders_screen_scroll'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.xl,
        ),
        child: Container(
          key: const Key('reminders_screen_card'),
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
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
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < reminders.length; i++) ...[
                if (i > 0)
                  Divider(
                    height: 1,
                    thickness: 1,
                    color: colors.borderSubtle,
                  ),
                ReminderRow(
                  icon: RemindersCard.iconForCategory(reminders[i].category),
                  iconColor: RemindersCard.colorForCategory(
                    colors,
                    reminders[i].category,
                  ),
                  title: reminders[i].title,
                  subtitle: reminders[i].subtitle,
                  timeLabel: reminders[i].timeLabel,
                  onTap: () => openReminderDestination(context, reminders[i]),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _RemindersAppBar extends StatelessWidget {
  const _RemindersAppBar({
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
              key: const Key('reminders_back_button'),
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
              'Reminders',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          StatusPill(
            key: const Key('reminders_count_pill'),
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
