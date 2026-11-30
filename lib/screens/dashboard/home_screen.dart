import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/dashboard/glucose_card.dart';
import '../../widgets/dashboard/quick_actions_row.dart';
import '../../widgets/dashboard/reminders_card.dart';
import '../../widgets/dashboard/risk_card.dart';
import '../../widgets/dashboard/summary_section.dart';
import '../glucose/glucose_screen.dart';

/// Home Dashboard screen (Phase 3 complete).
///
/// Consumes [DashboardProvider] for aggregate dashboard state and [AuthProvider]
/// for the signed-in user's name/initials, displaying the header, Blood Glucose
/// hero card, quick actions, daily summary, reminders, prediabetes risk card,
/// and screening disclaimer.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<DashboardProvider>().loadDashboard();
    });
  }

  String _greetingForHour(int hour) {
    if (hour < 12) return 'Good morning,';
    if (hour < 17) return 'Good afternoon,';
    return 'Good evening,';
  }

  String _firstName(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'there';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  String _initials(String? fullName) {
    final trimmed = fullName?.trim() ?? '';
    if (trimmed.isEmpty) return 'U';
    final parts = trimmed.split(RegExp(r'\s+'));
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts[1][0]}'.toUpperCase();
  }

  void _onNotificationsTap(BuildContext context) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        const SnackBar(
          content: Text('Notifications — Coming soon'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final user = context.watch<AuthProvider>().currentUser;
    final colors = context.appColors;

    if (dashboard.data == null && dashboard.isLoading) {
      return const SafeArea(
        child: SkeletonLoader(
          itemCount: 4,
          padding: EdgeInsets.all(AppSpacing.lg),
        ),
      );
    }

    if (dashboard.data == null && dashboard.errorMessage != null) {
      return SafeArea(
        child: ErrorState(
          message: dashboard.errorMessage!,
          onRetry: () =>
              context.read<DashboardProvider>().loadDashboard(refresh: true),
        ),
      );
    }

    final data = dashboard.data;
    final unreadCount = data?.unreadNotifications ?? 0;
    final glucose = data?.glucose;

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () =>
          context.read<DashboardProvider>().loadDashboard(refresh: true),
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: AppSpacing.xxxl * 3),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Stack(
              children: [
                const Positioned(
                  top: 0,
                  left: 0,
                  right: 0,
                  child: _HeaderBackdrop(),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _DashboardHeaderContent(
                      greeting: _greetingForHour(DateTime.now().hour),
                      firstName: _firstName(user?.name),
                      initials: _initials(user?.name),
                      unreadNotifications: unreadCount,
                      onBellTap: () => _onNotificationsTap(context),
                    ),
                    if (glucose != null)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.lg,
                        ),
                        // Opens the full Glucose Tracking screen.
                        child: GestureDetector(
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const GlucoseScreen(),
                              ),
                            );
                          },
                          child: GlucoseCard(glucose: glucose),
                        ),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.lg),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
              child: QuickActionsRow(),
            ),
            if (data != null) ...[
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: SummarySection(
                  water: data.water,
                  exercise: data.exercise,
                  medication: data.medication,
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: RemindersCard(reminders: data.reminders),
              ),
              if (data.risk != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: RiskCard(risk: data.risk!),
                ),
              ],
              const SizedBox(height: AppSpacing.md),
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: _MedicalDisclaimerBanner(),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _MedicalDisclaimerBanner extends StatelessWidget {
  const _MedicalDisclaimerBanner();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      key: const Key('dashboard_medical_disclaimer'),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.sm,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: colors.borderSubtle),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Icon(
            Icons.verified_user_outlined,
            size: 16,
            color: colors.textTertiary,
          ),
          const SizedBox(width: AppSpacing.xs),
          Expanded(
            child: Text(
              'Screening tool only — this is not a medical diagnosis.',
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

/// Curved brand-purple backdrop behind the greeting row and overlapping [GlucoseCard].
class _HeaderBackdrop extends StatelessWidget {
  const _HeaderBackdrop();

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final topInset = MediaQuery.paddingOf(context).top;

    return ClipRRect(
      borderRadius: const BorderRadius.vertical(
        bottom: Radius.circular(AppRadius.xxl),
      ),
      child: Container(
        height: topInset + 210,
        color: colors.bgPrimary,
      ),
    );
  }
}

class _DashboardHeaderContent extends StatelessWidget {
  const _DashboardHeaderContent({
    required this.greeting,
    required this.firstName,
    required this.initials,
    required this.unreadNotifications,
    required this.onBellTap,
  });

  final String greeting;
  final String firstName;
  final String initials;
  final int unreadNotifications;
  final VoidCallback onBellTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.md,
          AppSpacing.lg,
          AppSpacing.lg,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    greeting,
                    style: AppTextStyles.bodyMedium.copyWith(
                      color: colors.textOnPrimary.withValues(alpha: 0.85),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs),
                  Text(
                    firstName,
                    key: const Key('home_header_user_name'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.h2.copyWith(
                      color: colors.textOnPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Stack(
              clipBehavior: Clip.none,
              children: [
                IconButton(
                  key: const Key('home_header_bell_button'),
                  onPressed: onBellTap,
                  tooltip: 'Notifications',
                  iconSize: AppRadius.xxl,
                  icon: Icon(
                    Icons.notifications_none_rounded,
                    color: colors.textOnPrimary,
                    size: AppRadius.xxl,
                  ),
                ),
                if (unreadNotifications > 0)
                  Positioned(
                    key: const Key('home_header_unread_badge'),
                    top: AppSpacing.xs + 2,
                    right: AppSpacing.xs + 2,
                    child: Container(
                      width: AppSpacing.xs + 1,
                      height: AppSpacing.xs + 1,
                      decoration: BoxDecoration(
                        color: colors.dangerFill,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: colors.bgPrimary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: AppSpacing.sm),
            Container(
              key: const Key('home_header_avatar'),
              width: 46,
              height: 46,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: colors.bgLavender,
                shape: BoxShape.circle,
                border: Border.all(
                  color: colors.textOnPrimary.withValues(alpha: 0.85),
                  width: 2,
                ),
              ),
              child: Text(
                initials,
                style: AppTextStyles.titleCard.copyWith(
                  color: colors.textBrand,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
