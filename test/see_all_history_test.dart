import 'dart:async';

import 'package:aims_diabetes/core/dummy_data/dummy_dashboard.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/core/utils/reminders_helper.dart';
import 'package:aims_diabetes/models/dashboard_model.dart';
import 'package:aims_diabetes/models/glucose_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/home_screen.dart';
import 'package:aims_diabetes/screens/dashboard/reminders_screen.dart';
import 'package:aims_diabetes/screens/exercise/exercise_history_screen.dart';
import 'package:aims_diabetes/screens/exercise/exercise_screen.dart';
import 'package:aims_diabetes/screens/glucose/glucose_history_screen.dart';
import 'package:aims_diabetes/screens/glucose/glucose_screen.dart';
import 'package:aims_diabetes/screens/meals/meal_screen.dart';
import 'package:aims_diabetes/screens/medication/medication_screen.dart';
import 'package:aims_diabetes/screens/water/water_screen.dart';
import 'package:aims_diabetes/services/dashboard_service.dart';
import 'package:aims_diabetes/services/glucose_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:aims_diabetes/widgets/common/state_views.dart';
import 'package:aims_diabetes/widgets/exercise/exercise_log_tile.dart';
import 'package:aims_diabetes/widgets/glucose/glucose_reading_tile.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _PendingGlucoseService implements GlucoseService {
  final Completer<List<GlucoseLog>> completer = Completer<List<GlucoseLog>>();

  @override
  Future<List<GlucoseLog>> getReadings() => completer.future;

  @override
  Future<GlucoseLog> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
  }) =>
      throw UnimplementedError();

  @override
  Future<void> deleteReading(int id) => throw UnimplementedError();

  @override
  Future<GlucoseSummary> getSummary({int days = 7}) async =>
      const GlucoseSummary.empty();
}

class _EmptyRemindersDashboardService implements DashboardService {
  @override
  Future<DashboardData> getDashboard() async {
    return const DashboardData(
      water: DashboardWaterSummary(consumedLiters: 1.0, goalLiters: 2.0),
      exercise: DashboardExerciseSummary(activeMinutes: 30, goalMinutes: 60),
      medication: DashboardMedicationSummary(takenDoses: 2, totalDoses: 2),
      reminders: <DashboardReminder>[],
    );
  }
}

void main() {
  group('ExerciseProvider.recentLogs', () {
    test('populates multi-day recentLogs, updates on add/delete, and clears on clear()',
        () async {
      final now = DateTime.now();
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );
      final provider = ExerciseProvider(service);

      expect(provider.recentLogs, isEmpty);

      await provider.loadToday();
      expect(provider.todayLogs, hasLength(2));
      expect(provider.recentLogs, hasLength(8));

      final added = await provider.addWorkout(
        activity: 'Run',
        durationMin: 20,
        calories: 180,
        intensity: 'High',
      );
      expect(added, isTrue);
      expect(provider.todayLogs, hasLength(3));
      expect(provider.recentLogs, hasLength(9));

      final createdId = provider.recentLogs.first.id;
      final deleted = await provider.deleteWorkout(createdId);
      expect(deleted, isTrue);
      expect(provider.recentLogs, hasLength(8));

      provider.clear();
      expect(provider.todayLogs, isEmpty);
      expect(provider.recentLogs, isEmpty);
    });
  });

  group('buildMergedReminders (pure helper)', () {
    test('merges live pending medication, water, and lunch meal reminder identically to Home',
        () async {
      final now = DateTime.now();
      final baseReminders =
          DashboardData.fromJson(dummyDashboardJson(now: now)).reminders;

      final medProvider = MedicationProvider(
        MockMedicationService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        ),
      );
      final mealProvider = MealProvider(
        MockMealService(
          initialMeals: const [],
          simulatedDelay: Duration.zero,
          clock: () => now,
        ),
      );
      await medProvider.loadToday();
      await mealProvider.loadToday();

      final merged = buildMergedReminders(
        dashboardReminders: baseReminders,
        medicationProvider: medProvider,
        mealProvider: mealProvider,
      );

      // Pending evening Metformin dose + Water reminder + Log your lunch
      expect(merged.any((r) => r.category == 'medication'), isTrue);
      expect(merged.any((r) => r.category == 'water'), isTrue);
      expect(merged.any((r) => r.title == 'Log your lunch'), isTrue);

      // Once Lunch is logged, the lunch reminder disappears.
      await mealProvider.addMeal(
        mealType: 'Lunch',
        foodName: 'Grilled chicken bowl',
        carbsG: 35,
        calories: 420,
      );
      final afterLunch = buildMergedReminders(
        dashboardReminders: baseReminders,
        medicationProvider: medProvider,
        mealProvider: mealProvider,
      );
      expect(afterLunch.any((r) => r.title == 'Log your lunch'), isFalse);
      expect(afterLunch.any((r) => r.category == 'water'), isTrue);
    });

    test('falls back to dashboardReminders when module providers are null', () {
      final baseReminders = DashboardData.fromJson(dummyDashboardJson()).reminders;
      final merged = buildMergedReminders(
        dashboardReminders: baseReminders,
      );
      expect(merged, hasLength(baseReminders.length));
      expect(merged.map((r) => r.title), [
        'Metformin 500 mg',
        'Drink a glass of water',
        'Log your lunch',
      ]);
    });
  });

  group('GlucoseHistoryScreen & See all wiring', () {
    testWidgets('renders grouped readings by day from GlucoseProvider.readings',
        (tester) async {
      final now = DateTime.now();
      final provider = GlucoseProvider(
        MockGlucoseService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<GlucoseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const GlucoseHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('All Readings'), findsOneWidget);
      expect(find.text('28 readings'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsWidgets);
      expect(find.byType(GlucoseReadingTile), findsWidgets);
    });

    testWidgets('renders empty state when readings list is empty',
        (tester) async {
      final provider = GlucoseProvider(
        MockGlucoseService(
          initialReadings: const [],
          simulatedDelay: Duration.zero,
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<GlucoseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const GlucoseHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No readings yet'), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('renders SkeletonLoader while initial readings are loading',
        (tester) async {
      final pendingService = _PendingGlucoseService();
      final provider = GlucoseProvider(pendingService);

      await tester.pumpWidget(
        ChangeNotifierProvider<GlucoseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const GlucoseHistoryScreen(),
          ),
        ),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(SkeletonLoader), findsOneWidget);

      pendingService.completer.complete(const []);
      await tester.pumpAndSettle();
    });

    testWidgets('tapping See all on GlucoseScreen opens GlucoseHistoryScreen',
        (tester) async {
      final provider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<GlucoseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const GlucoseScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('glucose_see_all_button')));
      await tester.tap(find.byKey(const Key('glucose_see_all_button')));
      await tester.pumpAndSettle();

      expect(find.byType(GlucoseHistoryScreen), findsOneWidget);
      expect(find.text('All Readings'), findsOneWidget);
      expect(find.text('See all — Coming soon'), findsNothing);
    });
  });

  group('ExerciseHistoryScreen & See all wiring', () {
    testWidgets('renders multi-day grouped workouts from ExerciseProvider.recentLogs',
        (tester) async {
      final now = DateTime.now();
      final provider = ExerciseProvider(
        MockExerciseService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ExerciseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExerciseHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Workout History'), findsOneWidget);
      expect(find.text('8 workouts'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
      expect(find.text('Yesterday'), findsWidgets);
      expect(find.text('Cycle'), findsOneWidget);
      expect(find.byType(ExerciseLogTile), findsWidgets);
    });

    testWidgets('renders empty state when no workouts exist', (tester) async {
      final provider = ExerciseProvider(
        MockExerciseService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        ),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ExerciseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExerciseHistoryScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('No workouts logged yet'), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('tapping See all on ExerciseScreen opens ExerciseHistoryScreen',
        (tester) async {
      final provider = ExerciseProvider(
        MockExerciseService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(
        ChangeNotifierProvider<ExerciseProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const ExerciseScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.ensureVisible(
        find.byKey(const Key('exercise_see_all_button')),
      );
      await tester.tap(find.byKey(const Key('exercise_see_all_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ExerciseHistoryScreen), findsOneWidget);
      expect(find.text('Workout History'), findsOneWidget);
      expect(find.text('See all — Coming soon'), findsNothing);
    });
  });

  group('RemindersScreen & Home See all wiring', () {
    Widget wrapRemindersApp({
      required Widget child,
      DashboardService? dashboardService,
      bool includeModuleProviders = true,
    }) {
      final now = DateTime.now();
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider(MockAuthService()),
          ),
          ChangeNotifierProvider<DashboardProvider>(
            create: (_) => DashboardProvider(
              dashboardService ??
                  MockDashboardService(
                    simulatedDelay: Duration.zero,
                    clock: () => now,
                  ),
            ),
          ),
          if (includeModuleProviders) ...[
            ChangeNotifierProvider<MedicationProvider>(
              create: (_) => MedicationProvider(
                MockMedicationService(
                  simulatedDelay: Duration.zero,
                  clock: () => now,
                ),
              ),
            ),
            ChangeNotifierProvider<MealProvider>(
              create: (_) => MealProvider(
                MockMealService(
                  initialMeals: const [],
                  simulatedDelay: Duration.zero,
                  clock: () => now,
                ),
              ),
            ),
            ChangeNotifierProvider<WaterProvider>(
              create: (_) => WaterProvider(
                MockWaterService(
                  simulatedDelay: Duration.zero,
                  clock: () => now,
                ),
              ),
            ),
          ],
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          home: child,
        ),
      );
    }

    testWidgets('renders merged reminders and navigates on medication, meal, and water taps',
        (tester) async {
      await tester.pumpWidget(
        wrapRemindersApp(child: const RemindersScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('3 active'), findsOneWidget);
      expect(find.text('Metformin 500 mg'), findsOneWidget);
      expect(find.text('Drink a glass of water'), findsOneWidget);
      expect(find.text('Log your lunch'), findsOneWidget);

      // 1) Medication tap -> MedicationScreen
      await tester.tap(find.text('Metformin 500 mg'));
      await tester.pumpAndSettle();
      expect(find.byType(MedicationScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(MedicationScreen))).pop();
      await tester.pumpAndSettle();

      // 2) Meal tap -> MealScreen
      await tester.tap(find.text('Log your lunch'));
      await tester.pumpAndSettle();
      expect(find.byType(MealScreen), findsOneWidget);
      Navigator.of(tester.element(find.byType(MealScreen))).pop();
      await tester.pumpAndSettle();

      // 3) Water tap -> WaterScreen
      await tester.tap(find.text('Drink a glass of water'));
      await tester.pumpAndSettle();
      expect(find.byType(WaterScreen), findsOneWidget);
    });

    testWidgets('renders "You\'re all caught up" empty state when no reminders remain',
        (tester) async {
      await tester.pumpWidget(
        wrapRemindersApp(
          child: const RemindersScreen(),
          dashboardService: _EmptyRemindersDashboardService(),
          includeModuleProviders: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text("You're all caught up"), findsOneWidget);
      expect(find.byType(EmptyState), findsOneWidget);
    });

    testWidgets('Home RemindersCard keeps identical items and See all opens RemindersScreen',
        (tester) async {
      await tester.pumpWidget(
        wrapRemindersApp(child: const Scaffold(body: HomeScreen())),
      );
      await tester.pumpAndSettle();

      expect(find.text('Metformin 500 mg'), findsOneWidget);
      expect(find.text('Drink a glass of water'), findsOneWidget);
      expect(find.text('Log your lunch'), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('dashboard_reminders_see_all')),
      );
      await tester.tap(find.byKey(const Key('dashboard_reminders_see_all')));
      await tester.pumpAndSettle();

      expect(find.byType(RemindersScreen), findsOneWidget);
      expect(find.text('Reminders — Coming soon'), findsNothing);
    });
  });
}
