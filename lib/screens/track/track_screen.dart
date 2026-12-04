import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/glucose_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/water_provider.dart';
import '../../widgets/common/state_views.dart';
import '../../widgets/common/status_pill.dart';
import '../../widgets/track/track_quick_log_row.dart';
import '../../widgets/track/track_week_strip.dart';
import '../exercise/exercise_screen.dart';
import '../exercise/log_workout_screen.dart';
import '../glucose/add_glucose_reading_screen.dart';
import '../glucose/glucose_screen.dart';
import '../meals/add_meal_screen.dart';
import '../meals/meal_screen.dart';
import '../medication/medication_screen.dart';
import '../water/add_water_screen.dart';
import '../water/water_screen.dart';

/// Health Tracking Hub screen (Figma `04 · Health Tracking`, node `24:68`).
///
/// Aggregates the five existing tracking providers (`GlucoseProvider`,
/// `MealProvider`, `MedicationProvider`, `WaterProvider`, `ExerciseProvider`)
/// with no new models/services/providers:
/// - Informational Mon–Sun week strip with today highlighted.
/// - 5-tile "Log an entry" quick-action row opening each module's log/add flow.
/// - Unified newest-first "Today's log" timeline merging today's entries from
///   all five modules, where each row opens its module's view screen.
class TrackScreen extends StatefulWidget {
  const TrackScreen({super.key});

  @override
  State<TrackScreen> createState() => _TrackScreenState();
}

class _TrackScreenState extends State<TrackScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadAll(refresh: false);
    });
  }

  void _loadAll({required bool refresh}) {
    try {
      context.read<GlucoseProvider>().loadReadings(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without GlucoseProvider.
    }
    try {
      context.read<WaterProvider>().loadToday(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without WaterProvider.
    }
    try {
      context.read<ExerciseProvider>().loadToday(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without ExerciseProvider.
    }
    try {
      context.read<MedicationProvider>().loadToday(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without MedicationProvider.
    }
    try {
      context.read<MealProvider>().loadToday(refresh: refresh);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without MealProvider.
    }
  }

  Future<void> _handleRefresh(BuildContext context) async {
    Future<void>? glucoseFuture;
    try {
      glucoseFuture =
          context.read<GlucoseProvider>().loadReadings(refresh: true);
    } on ProviderNotFoundException catch (_) {}

    Future<void>? waterFuture;
    try {
      waterFuture = context.read<WaterProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {}

    Future<void>? exerciseFuture;
    try {
      exerciseFuture =
          context.read<ExerciseProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {}

    Future<void>? medicationFuture;
    try {
      medicationFuture =
          context.read<MedicationProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {}

    Future<void>? mealFuture;
    try {
      mealFuture = context.read<MealProvider>().loadToday(refresh: true);
    } on ProviderNotFoundException catch (_) {}

    await Future.wait([
      ?glucoseFuture,
      ?waterFuture,
      ?exerciseFuture,
      ?medicationFuture,
      ?mealFuture,
    ]);
  }

  static bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  static String _formatClockTime(DateTime dt) {
    final local = dt.toLocal();
    final hour12 = local.hour % 12 == 0 ? 12 : local.hour % 12;
    final minute = local.minute.toString().padLeft(2, '0');
    final period = local.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$minute $period';
  }

  static String _formatGlucoseValue(double value) {
    if (value == value.roundToDouble()) return '${value.toInt()}';
    return value.toStringAsFixed(1);
  }

  List<_TrackLogEntry> _buildMergedEntries({
    required BuildContext context,
    required AppThemeColors colors,
    required GlucoseProvider? glucoseProvider,
    required MealProvider? mealProvider,
    required MedicationProvider? medicationProvider,
    required WaterProvider? waterProvider,
    required ExerciseProvider? exerciseProvider,
  }) {
    final now = DateTime.now().toLocal();
    final entries = <_TrackLogEntry>[];

    // 1) Glucose (today's readings only)
    if (glucoseProvider != null) {
      for (final reading in glucoseProvider.readings) {
        if (!_isSameLocalDay(reading.recordedAt, now)) continue;
        entries.add(
          _TrackLogEntry(
            keyId: 'glucose_${reading.id}',
            icon: Icons.water_drop_outlined,
            iconBg: colors.infoSubtle,
            iconColor: colors.infoFill,
            title: 'Blood glucose',
            subtitle: reading.measurementType,
            valueLabel: '${_formatGlucoseValue(reading.glucoseValue)} mg/dL',
            valueColor: colors.textPrimary,
            timestamp: reading.recordedAt.toLocal(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const GlucoseScreen()),
            ),
          ),
        );
      }
    }

    // 2) Meals (today's meals)
    if (mealProvider != null) {
      for (final meal in mealProvider.todayMeals) {
        entries.add(
          _TrackLogEntry(
            keyId: 'meal_${meal.id}',
            icon: Icons.restaurant_outlined,
            iconBg: colors.warningSubtle,
            iconColor: colors.warningFill,
            title: meal.mealType,
            subtitle: meal.foodName,
            valueLabel: '${meal.carbsG} g carbs',
            valueColor: colors.warningText,
            timestamp: meal.loggedAt.toLocal(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MealScreen()),
            ),
          ),
        );
      }
    }

    // 3) Medication (today's TAKEN doses only, using scheduled time)
    if (medicationProvider != null) {
      for (final dose in medicationProvider.todayDoses) {
        if (!dose.isTaken) continue;
        entries.add(
          _TrackLogEntry(
            keyId: 'medication_${dose.id}',
            icon: Icons.medication_outlined,
            iconBg: colors.successSubtle,
            iconColor: colors.successFill,
            title: dose.medicationName,
            subtitle: dose.dosage,
            valueLabel: 'Taken',
            valueColor: colors.successText,
            timestamp: dose.scheduledAt.toLocal(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const MedicationScreen()),
            ),
          ),
        );
      }
    }

    // 4) Water (today's logs)
    if (waterProvider != null) {
      for (final log in waterProvider.todayLogs) {
        entries.add(
          _TrackLogEntry(
            keyId: 'water_${log.id}',
            icon: Icons.local_drink_outlined,
            iconBg: colors.infoSubtle,
            iconColor: colors.infoFill,
            title: 'Water',
            subtitle: 'Hydration',
            valueLabel: '+${log.amountMl} mL',
            valueColor: colors.infoText,
            timestamp: log.recordedAt.toLocal(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const WaterScreen()),
            ),
          ),
        );
      }
    }

    // 5) Exercise (today's workouts)
    if (exerciseProvider != null) {
      for (final log in exerciseProvider.todayLogs) {
        entries.add(
          _TrackLogEntry(
            keyId: 'exercise_${log.id}',
            icon: Icons.monitor_heart_outlined,
            iconBg: colors.successSubtle,
            iconColor: colors.successFill,
            title: log.activity,
            subtitle: log.intensity,
            valueLabel: '${log.durationMin} min',
            valueColor: colors.textPrimary,
            timestamp: log.performedAt.toLocal(),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute<void>(builder: (_) => const ExerciseScreen()),
            ),
          ),
        );
      }
    }

    entries.sort((a, b) => b.timestamp.compareTo(a.timestamp));
    return entries;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    GlucoseProvider? glucoseProvider;
    try {
      glucoseProvider = context.watch<GlucoseProvider>();
    } on ProviderNotFoundException catch (_) {
      glucoseProvider = null;
    }

    MealProvider? mealProvider;
    try {
      mealProvider = context.watch<MealProvider>();
    } on ProviderNotFoundException catch (_) {
      mealProvider = null;
    }

    MedicationProvider? medicationProvider;
    try {
      medicationProvider = context.watch<MedicationProvider>();
    } on ProviderNotFoundException catch (_) {
      medicationProvider = null;
    }

    WaterProvider? waterProvider;
    try {
      waterProvider = context.watch<WaterProvider>();
    } on ProviderNotFoundException catch (_) {
      waterProvider = null;
    }

    ExerciseProvider? exerciseProvider;
    try {
      exerciseProvider = context.watch<ExerciseProvider>();
    } on ProviderNotFoundException catch (_) {
      exerciseProvider = null;
    }

    final entries = _buildMergedEntries(
      context: context,
      colors: colors,
      glucoseProvider: glucoseProvider,
      mealProvider: mealProvider,
      medicationProvider: medicationProvider,
      waterProvider: waterProvider,
      exerciseProvider: exerciseProvider,
    );

    final isAnyInitialLoading =
        (glucoseProvider != null &&
            glucoseProvider.isLoading &&
            !glucoseProvider.hasLoaded) ||
        (mealProvider != null &&
            mealProvider.isLoading &&
            !mealProvider.hasLoaded) ||
        (medicationProvider != null &&
            medicationProvider.isLoading &&
            !medicationProvider.hasLoaded) ||
        (waterProvider != null &&
            waterProvider.isLoading &&
            !waterProvider.hasLoaded) ||
        (exerciseProvider != null &&
            exerciseProvider.isLoading &&
            !exerciseProvider.hasLoaded);

    final showSkeleton = entries.isEmpty && isAnyInitialLoading;

    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          const _TrackAppBar(),
          Expanded(
            child: showSkeleton
                ? const SkeletonLoader(
                    itemCount: 4,
                    padding: EdgeInsets.all(AppSpacing.lg),
                  )
                : RefreshIndicator(
                    color: colors.bgPrimary,
                    onRefresh: () => _handleRefresh(context),
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(
                        AppSpacing.lg,
                        AppSpacing.sm,
                        AppSpacing.lg,
                        AppSpacing.xxxl * 3,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const TrackWeekStrip(),
                          const SizedBox(height: AppSpacing.lg),
                          Text(
                            'Log an entry',
                            style: AppTextStyles.h3.copyWith(
                              color: colors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          TrackQuickLogRow(
                            onGlucoseTap: () => Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) =>
                                    const AddGlucoseReadingScreen(),
                              ),
                            ),
                            onMealTap: () => Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => const AddMealScreen(),
                              ),
                            ),
                            onExerciseTap: () => Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => const LogWorkoutScreen(),
                              ),
                            ),
                            onMedsTap: () => Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const MedicationScreen(),
                              ),
                            ),
                            onWaterTap: () => Navigator.of(context).push(
                              MaterialPageRoute<bool>(
                                builder: (_) => const AddWaterScreen(),
                              ),
                            ),
                          ),
                          const SizedBox(height: AppSpacing.lg),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  "Today's log",
                                  style: AppTextStyles.h3.copyWith(
                                    color: colors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '${entries.length} ${entries.length == 1 ? 'entry' : 'entries'}',
                                style: AppTextStyles.bodyDefault.copyWith(
                                  color: colors.textTertiary,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Container(
                            key: const Key('track_today_log_card'),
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
                                  color: colors.textPrimary
                                      .withValues(alpha: 0.05),
                                  blurRadius: AppSpacing.md,
                                  offset: const Offset(0, AppSpacing.xxs),
                                ),
                              ],
                            ),
                            child: entries.isEmpty
                                ? Padding(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: AppSpacing.lg,
                                    ),
                                    child: Text(
                                      'No entries logged yet today.',
                                      textAlign: TextAlign.center,
                                      style: AppTextStyles.bodyDefault.copyWith(
                                        color: colors.textSecondary,
                                      ),
                                    ),
                                  )
                                : ListView.separated(
                                    shrinkWrap: true,
                                    physics:
                                        const NeverScrollableScrollPhysics(),
                                    itemCount: entries.length,
                                    separatorBuilder: (context, index) =>
                                        Divider(
                                      height: 1,
                                      thickness: 1,
                                      color: colors.borderSubtle,
                                    ),
                                    itemBuilder: (context, index) {
                                      final entry = entries[index];
                                      return _TrackLogRow(
                                        entry: entry,
                                        timeLabel:
                                            _formatClockTime(entry.timestamp),
                                      );
                                    },
                                  ),
                          ),
                        ],
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _TrackAppBar extends StatelessWidget {
  const _TrackAppBar();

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
          // Balanced spacer (Track is a root tab — no back button).
          const SizedBox(width: 64, height: 32),
          Expanded(
            child: Text(
              'Health Tracking',
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const StatusPill(
            key: Key('track_today_pill'),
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

class _TrackLogEntry {
  const _TrackLogEntry({
    required this.keyId,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.valueLabel,
    required this.valueColor,
    required this.timestamp,
    required this.onTap,
  });

  final String keyId;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String valueLabel;
  final Color valueColor;
  final DateTime timestamp;
  final VoidCallback onTap;
}

class _TrackLogRow extends StatelessWidget {
  const _TrackLogRow({
    required this.entry,
    required this.timeLabel,
  });

  final _TrackLogEntry entry;
  final String timeLabel;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      key: Key('track_log_row_${entry.keyId}'),
      onTap: entry.onTap,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: entry.iconBg,
                borderRadius: BorderRadius.circular(AppRadius.sm + 1),
              ),
              child: Icon(entry.icon, color: entry.iconColor, size: 22),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    entry.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.labelStrong.copyWith(
                      color: colors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.xxs / 2),
                  Text(
                    entry.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppTextStyles.captionDefault.copyWith(
                      color: colors.textTertiary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.sm),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  entry.valueLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.labelStrong.copyWith(
                    color: entry.valueColor,
                  ),
                ),
                const SizedBox(height: AppSpacing.xxs / 2),
                Text(
                  timeLabel,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textTertiary,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
