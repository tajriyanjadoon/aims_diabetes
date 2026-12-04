import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/exercise/log_workout_screen.dart';
import 'package:aims_diabetes/screens/glucose/add_glucose_reading_screen.dart';
import 'package:aims_diabetes/screens/glucose/glucose_screen.dart';
import 'package:aims_diabetes/screens/meals/add_meal_screen.dart';
import 'package:aims_diabetes/screens/medication/medication_screen.dart';
import 'package:aims_diabetes/screens/track/track_screen.dart';
import 'package:aims_diabetes/screens/water/add_water_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _buildTrackApp({
  required GlucoseProvider glucoseProvider,
  required MealProvider mealProvider,
  required MedicationProvider medicationProvider,
  required WaterProvider waterProvider,
  required ExerciseProvider exerciseProvider,
  Widget child = const Scaffold(body: TrackScreen()),
  ThemeMode themeMode = ThemeMode.light,
}) {
  final authProvider = AuthProvider(MockAuthService());
  final dashboardProvider = DashboardProvider(
    MockDashboardService(simulatedDelay: Duration.zero),
  );
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<DashboardProvider>.value(value: dashboardProvider),
      ChangeNotifierProvider<GlucoseProvider>.value(value: glucoseProvider),
      ChangeNotifierProvider<MealProvider>.value(value: mealProvider),
      ChangeNotifierProvider<MedicationProvider>.value(
        value: medicationProvider,
      ),
      ChangeNotifierProvider<WaterProvider>.value(value: waterProvider),
      ChangeNotifierProvider<ExerciseProvider>.value(value: exerciseProvider),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: child,
    ),
  );
}

void main() {
  group('TrackScreen widget tests', () {
    testWidgets(
      'populated state renders header, week strip, 5 Log-an-entry tiles, and merged Today log (15 entries)',
      (tester) async {
        final glucoseProvider = GlucoseProvider(
          MockGlucoseService(simulatedDelay: Duration.zero),
        );
        final mealProvider = MealProvider(
          MockMealService(simulatedDelay: Duration.zero),
        );
        final medicationProvider = MedicationProvider(
          MockMedicationService(simulatedDelay: Duration.zero),
        );
        final waterProvider = WaterProvider(
          MockWaterService(simulatedDelay: Duration.zero),
        );
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(
          _buildTrackApp(
            glucoseProvider: glucoseProvider,
            mealProvider: mealProvider,
            medicationProvider: medicationProvider,
            waterProvider: waterProvider,
            exerciseProvider: exerciseProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Health Tracking'), findsOneWidget);
        expect(find.byKey(const Key('track_today_pill')), findsOneWidget);
        expect(find.byKey(const Key('track_week_strip')), findsOneWidget);
        expect(find.byKey(const Key('track_week_today_pill')), findsOneWidget);

        // 5 "Log an entry" tiles
        expect(find.text('Log an entry'), findsOneWidget);
        expect(find.byKey(const Key('track_quick_glucose')), findsOneWidget);
        expect(find.byKey(const Key('track_quick_meal')), findsOneWidget);
        expect(find.byKey(const Key('track_quick_exercise')), findsOneWidget);
        expect(find.byKey(const Key('track_quick_meds')), findsOneWidget);
        expect(find.byKey(const Key('track_quick_water')), findsOneWidget);

        // Merged Today's log: 4 glucose + 3 meals + 2 taken meds + 4 water + 2 exercise = 15
        expect(find.text("Today's log"), findsOneWidget);
        expect(find.text('15 entries'), findsOneWidget);
        expect(find.byKey(const Key('track_today_log_card')), findsOneWidget);
        expect(find.text('112 mg/dL'), findsOneWidget);
        expect(find.text('Taken'), findsNWidgets(2));
      },
    );

    testWidgets(
      'empty state across all 5 providers renders "0 entries" cleanly',
      (tester) async {
        final glucoseProvider = GlucoseProvider(
          MockGlucoseService(
            initialReadings: const [],
            simulatedDelay: Duration.zero,
          ),
        );
        final mealProvider = MealProvider(
          MockMealService(
            initialMeals: const [],
            simulatedDelay: Duration.zero,
          ),
        );
        final medicationProvider = MedicationProvider(
          MockMedicationService(
            initialMedications: const [],
            initialDoses: const [],
            simulatedDelay: Duration.zero,
          ),
        );
        final waterProvider = WaterProvider(
          MockWaterService(
            initialLogs: const [],
            simulatedDelay: Duration.zero,
          ),
        );
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(
            initialLogs: const [],
            simulatedDelay: Duration.zero,
          ),
        );

        await tester.pumpWidget(
          _buildTrackApp(
            glucoseProvider: glucoseProvider,
            mealProvider: mealProvider,
            medicationProvider: medicationProvider,
            waterProvider: waterProvider,
            exerciseProvider: exerciseProvider,
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('0 entries'), findsOneWidget);
        expect(find.text('No entries logged yet today.'), findsOneWidget);
      },
    );

    testWidgets(
      'Log-an-entry tiles open their Add/Medication screens and a log row opens its module view screen',
      (tester) async {
        final glucoseProvider = GlucoseProvider(
          MockGlucoseService(simulatedDelay: Duration.zero),
        );
        final mealProvider = MealProvider(
          MockMealService(simulatedDelay: Duration.zero),
        );
        final medicationProvider = MedicationProvider(
          MockMedicationService(simulatedDelay: Duration.zero),
        );
        final waterProvider = WaterProvider(
          MockWaterService(simulatedDelay: Duration.zero),
        );
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(
          _buildTrackApp(
            glucoseProvider: glucoseProvider,
            mealProvider: mealProvider,
            medicationProvider: medicationProvider,
            waterProvider: waterProvider,
            exerciseProvider: exerciseProvider,
          ),
        );
        await tester.pumpAndSettle();

        // 1) Glucose quick-log -> AddGlucoseReadingScreen
        await tester.tap(find.byKey(const Key('track_quick_glucose')));
        await tester.pumpAndSettle();
        expect(find.byType(AddGlucoseReadingScreen), findsOneWidget);
        Navigator.of(
          tester.element(find.byType(AddGlucoseReadingScreen)),
        ).pop();
        await tester.pumpAndSettle();

        // 2) Meal quick-log -> AddMealScreen
        await tester.tap(find.byKey(const Key('track_quick_meal')));
        await tester.pumpAndSettle();
        expect(find.byType(AddMealScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(AddMealScreen))).pop();
        await tester.pumpAndSettle();

        // 3) Exercise quick-log -> LogWorkoutScreen
        await tester.tap(find.byKey(const Key('track_quick_exercise')));
        await tester.pumpAndSettle();
        expect(find.byType(LogWorkoutScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(LogWorkoutScreen))).pop();
        await tester.pumpAndSettle();

        // 4) Meds quick-log -> MedicationScreen
        await tester.tap(find.byKey(const Key('track_quick_meds')));
        await tester.pumpAndSettle();
        expect(find.byType(MedicationScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(MedicationScreen))).pop();
        await tester.pumpAndSettle();

        // 5) Water quick-log -> AddWaterScreen
        await tester.tap(find.byKey(const Key('track_quick_water')));
        await tester.pumpAndSettle();
        expect(find.byType(AddWaterScreen), findsOneWidget);
        Navigator.of(tester.element(find.byType(AddWaterScreen))).pop();
        await tester.pumpAndSettle();

        // 6) Tapping a Blood glucose log row opens GlucoseScreen
        await tester.tap(find.text('112 mg/dL'));
        await tester.pumpAndSettle();
        expect(find.byType(GlucoseScreen), findsOneWidget);
      },
    );

    testWidgets(
      'switching to the Track tab in MainShell renders TrackScreen',
      (tester) async {
        final glucoseProvider = GlucoseProvider(
          MockGlucoseService(simulatedDelay: Duration.zero),
        );
        final mealProvider = MealProvider(
          MockMealService(simulatedDelay: Duration.zero),
        );
        final medicationProvider = MedicationProvider(
          MockMedicationService(simulatedDelay: Duration.zero),
        );
        final waterProvider = WaterProvider(
          MockWaterService(simulatedDelay: Duration.zero),
        );
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(
          _buildTrackApp(
            glucoseProvider: glucoseProvider,
            mealProvider: mealProvider,
            medicationProvider: medicationProvider,
            waterProvider: waterProvider,
            exerciseProvider: exerciseProvider,
            child: const MainShell(),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('nav_tab_track')));
        await tester.pumpAndSettle();

        expect(find.byType(TrackScreen), findsOneWidget);
        expect(find.text('Health Tracking'), findsOneWidget);
      },
    );
  });
}
