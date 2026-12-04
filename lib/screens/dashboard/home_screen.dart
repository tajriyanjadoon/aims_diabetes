import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../models/dashboard_model.dart';
import '../../models/exercise_model.dart';
import '../../models/meal_model.dart';
import '../../models/medication_model.dart';
import '../../models/water_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/glucose_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/risk_provider.dart';
import '../../providers/water_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/dashboard/glucose_card.dart';
import '../../widgets/dashboard/quick_actions_row.dart';
import '../../widgets/dashboard/reminders_card.dart';
import '../../widgets/dashboard/risk_card.dart';
import '../../widgets/dashboard/summary_section.dart';
import '../../widgets/medication/medication_dose_tile.dart';
import '../analytics/analytics_screen.dart';
import '../glucose/glucose_screen.dart';
import '../meals/meal_screen.dart';
import '../medication/medication_screen.dart';
import '../notifications/notifications_screen.dart';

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
      // Single source of truth for glucose: load GlucoseProvider alongside
      // DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<GlucoseProvider>().loadReadings();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without GlucoseProvider.
      }
      // Single source of truth for water: load WaterProvider alongside
      // DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<WaterProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without WaterProvider.
      }
      // Single source of truth for exercise: load ExerciseProvider alongside
      // DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<ExerciseProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without ExerciseProvider.
      }
      // Single source of truth for medication: load MedicationProvider alongside
      // DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<MedicationProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without MedicationProvider.
      }
      // Single source of truth for meals: load MealProvider alongside
      // DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<MealProvider>().loadToday();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without MealProvider.
      }
      // Single source of truth for prediabetes risk: load RiskProvider
      // alongside DashboardProvider (relies on duplicate-request guard).
      try {
        final userBmi = context.read<AuthProvider>().currentUser?.bmi;
        context.read<RiskProvider>().loadInitial(userBmi: userBmi);
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without RiskProvider.
      }
      // Single source of truth for notifications: load NotificationProvider
      // alongside DashboardProvider (relies on duplicate-request guard).
      try {
        context.read<NotificationProvider>().loadInitial();
      } on ProviderNotFoundException catch (_) {
        // Allows isolated AuthGate widget tests to run without NotificationProvider.
      }
    });
  }

  Future<void> _handleRefresh(BuildContext context) async {
    final dashboardFuture =
        context.read<DashboardProvider>().loadDashboard(refresh: true);
    Future<void>? glucoseFuture;
    try {
      glucoseFuture =
          context.read<GlucoseProvider>().loadReadings(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without GlucoseProvider.
    }
    Future<void>? waterFuture;
    try {
      waterFuture = context.read<WaterProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without WaterProvider.
    }
    Future<void>? exerciseFuture;
    try {
      exerciseFuture =
          context.read<ExerciseProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without ExerciseProvider.
    }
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
    Future<void>? riskFuture;
    try {
      final userBmi = context.read<AuthProvider>().currentUser?.bmi;
      riskFuture = context.read<RiskProvider>().loadInitial(
            userBmi: userBmi,
            refresh: true,
          );
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without RiskProvider.
    }
    Future<void>? notificationFuture;
    try {
      notificationFuture =
          context.read<NotificationProvider>().loadInitial(refresh: true);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests to run without NotificationProvider.
    }
    await Future.wait([
      dashboardFuture,
      ?glucoseFuture,
      ?waterFuture,
      ?exerciseFuture,
      ?medicationFuture,
      ?mealFuture,
      ?riskFuture,
      ?notificationFuture,
    ]);
  }

  /// Merges live pending medication doses (from [MedicationProvider]) and a
  /// live `"Log your lunch"` reminder (shown only when [MealProvider] has no
  /// `'Lunch'` logged today) with the remaining reminders from
  /// [DashboardProvider]. Keeps [RemindersCard] purely presentational.
  List<DashboardReminder> _buildMergedReminders(
    List<DashboardReminder> dashboardReminders,
    MedicationProvider? medicationProvider,
    MealProvider? mealProvider,
  ) {
    final result = <DashboardReminder>[];

    // 1) Medication reminders (live when MedicationProvider is present).
    if (medicationProvider != null) {
      result.addAll(
        medicationProvider.pendingDoses
            .where((dose) => dose.remindersEnabled)
            .map(
              (dose) => DashboardReminder(
                id: 'med_dose_${dose.id}',
                title: '${dose.medicationName} ${dose.dosage}'.trim(),
                subtitle: (dose.notes != null && dose.notes!.trim().isNotEmpty)
                    ? dose.notes!.trim()
                    : 'Scheduled dose',
                timeLabel:
                    MedicationDoseTile.formatScheduledTime(dose.scheduledAt),
                category: 'medication',
                isCompleted: false,
              ),
            ),
      );
    } else {
      result.addAll(
        dashboardReminders.where((r) {
          final cat = r.category.trim().toLowerCase();
          return cat == 'medication' || cat == 'med' || cat == 'pill';
        }),
      );
    }

    // 2) Remaining non-medication, non-meal reminders (e.g. water).
    result.addAll(
      dashboardReminders.where((r) {
        final cat = r.category.trim().toLowerCase();
        return cat != 'medication' &&
            cat != 'med' &&
            cat != 'pill' &&
            cat != 'meal' &&
            cat != 'food';
      }),
    );

    // 3) Meal reminder: live when MealProvider is present (shown only while
    //    no Lunch is logged today); falls back to DashboardProvider otherwise.
    if (mealProvider != null) {
      if (!mealProvider.hasMealType('Lunch')) {
        result.add(
          const DashboardReminder(
            id: 'meal_lunch',
            title: 'Log your lunch',
            subtitle: 'Meal tracking',
            timeLabel: '2:00 PM',
            category: 'meal',
            isCompleted: false,
          ),
        );
      }
    } else {
      result.addAll(
        dashboardReminders.where((r) {
          final cat = r.category.trim().toLowerCase();
          return cat == 'meal' || cat == 'food';
        }),
      );
    }

    return result;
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
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const NotificationsScreen(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final user = context.watch<AuthProvider>().currentUser;
    // Glucose is sourced from GlucoseProvider (single source of truth);
    // DashboardProvider.data.glucose is left unused for now.
    GlucoseProvider? glucoseProvider;
    try {
      glucoseProvider = context.watch<GlucoseProvider>();
    } on ProviderNotFoundException catch (_) {
      glucoseProvider = null;
    }
    // Water is sourced from WaterProvider (single source of truth);
    // DashboardProvider.data.water is left unused for now.
    WaterProvider? waterProvider;
    try {
      waterProvider = context.watch<WaterProvider>();
    } on ProviderNotFoundException catch (_) {
      waterProvider = null;
    }
    // Exercise is sourced from ExerciseProvider (single source of truth);
    // DashboardProvider.data.exercise is left unused for now.
    ExerciseProvider? exerciseProvider;
    try {
      exerciseProvider = context.watch<ExerciseProvider>();
    } on ProviderNotFoundException catch (_) {
      exerciseProvider = null;
    }
    // Medication is sourced from MedicationProvider (single source of truth);
    // DashboardProvider.data.medication is left unused for now.
    MedicationProvider? medicationProvider;
    try {
      medicationProvider = context.watch<MedicationProvider>();
    } on ProviderNotFoundException catch (_) {
      medicationProvider = null;
    }
    // Meals is watched so the "Log your lunch" reminder auto-clears once
    // a Lunch meal is logged today.
    MealProvider? mealProvider;
    try {
      mealProvider = context.watch<MealProvider>();
    } on ProviderNotFoundException catch (_) {
      mealProvider = null;
    }
    // Risk is watched so completing and saving a risk assessment updates the
    // Home RiskCard live (falls back to DashboardProvider.data.risk when absent).
    RiskProvider? riskProvider;
    try {
      riskProvider = context.watch<RiskProvider>();
    } on ProviderNotFoundException catch (_) {
      riskProvider = null;
    }
    // Notifications is watched so the Home bell unread badge syncs live with
    // NotificationProvider.unreadCount (falls back to dashboard data when absent).
    NotificationProvider? notificationProvider;
    try {
      notificationProvider = context.watch<NotificationProvider>();
    } on ProviderNotFoundException catch (_) {
      notificationProvider = null;
    }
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
          onRetry: () => _handleRefresh(context),
        ),
      );
    }

    final data = dashboard.data;
    final unreadCount =
        (notificationProvider != null && notificationProvider.hasLoaded)
            ? notificationProvider.unreadCount
            : (data?.unreadNotifications ?? 0);
    final latestGlucose = glucoseProvider?.latestReading;
    final glucoseSeries = glucoseProvider?.dailySeries ?? const [];
    final isGlucoseLoading = glucoseProvider != null &&
        glucoseProvider.isLoading &&
        !glucoseProvider.hasLoaded;
    final waterSummary =
        waterProvider?.summary ?? const WaterDailySummary.empty();
    final isWaterLoading = waterProvider != null &&
        waterProvider.isLoading &&
        !waterProvider.hasLoaded;
    final exerciseSummary =
        exerciseProvider?.summary ?? const ExerciseSummary.empty();
    final isExerciseLoading = exerciseProvider != null &&
        exerciseProvider.isLoading &&
        !exerciseProvider.hasLoaded;
    final medicationSummary =
        medicationProvider?.summary ?? const MedicationSummary.empty();
    final isMedicationLoading = medicationProvider != null &&
        medicationProvider.isLoading &&
        !medicationProvider.hasLoaded;
    final mealSummary =
        mealProvider?.summary ?? const MealDailySummary.empty();
    final isMealLoading = mealProvider != null &&
        mealProvider.isLoading &&
        !mealProvider.hasLoaded;
    final effectiveRisk =
        riskProvider?.latestResult?.toDashboardSummary(now: DateTime.now()) ??
            data?.risk;
    final mergedReminders = data != null
        ? _buildMergedReminders(
            data.reminders,
            medicationProvider,
            mealProvider,
          )
        : const <DashboardReminder>[];

    return RefreshIndicator(
      color: colors.bgPrimary,
      onRefresh: () => _handleRefresh(context),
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
                        child: GlucoseCard(
                          latestReading:
                              isGlucoseLoading ? null : latestGlucose,
                          dailySeries: isGlucoseLoading
                              ? const []
                              : glucoseSeries,
                          isLoading: isGlucoseLoading,
                        ),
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
                  water: waterSummary,
                  isWaterLoading: isWaterLoading,
                  exercise: exerciseSummary,
                  isExerciseLoading: isExerciseLoading,
                  medication: medicationSummary,
                  isMedicationLoading: isMedicationLoading,
                  meal: mealSummary,
                  isMealLoading: isMealLoading,
                  onAnalyticsTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AnalyticsScreen(),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                child: RemindersCard(
                  reminders: mergedReminders,
                  onReminderTap: (reminder) {
                    final cat = reminder.category.trim().toLowerCase();
                    if (cat == 'meal' || cat == 'food') {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MealScreen(),
                        ),
                      );
                    } else if (cat == 'medication' ||
                        cat == 'med' ||
                        cat == 'pill') {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const MedicationScreen(),
                        ),
                      );
                    }
                  },
                ),
              ),
              if (effectiveRisk != null) ...[
                const SizedBox(height: AppSpacing.lg),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpacing.lg),
                  child: RiskCard(risk: effectiveRisk),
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
