import 'package:aims_diabetes/core/theme/app_colors.dart';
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

  group('TrackScreen day selection', () {
    // Wednesday, Dec 9, 2026: Mon = Dec 7 (day 0), Tue = Dec 8 (day 1),
    // Wed = Dec 9 (day 2, today), Thu–Sun = Dec 10–13 (days 3..6, future).
    final wednesday = DateTime(2026, 12, 9, 15, 0);

    Widget buildPinnedTrackApp({bool empty = false}) {
      DateTime clock() => wednesday;
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(
          initialReadings: empty ? const [] : null,
          simulatedDelay: Duration.zero,
          clock: clock,
        ),
      );
      final mealProvider = MealProvider(
        MockMealService(
          initialMeals: empty ? const [] : null,
          simulatedDelay: Duration.zero,
          clock: clock,
        ),
      );
      final medicationProvider = MedicationProvider(
        MockMedicationService(
          initialMedications: empty ? const [] : null,
          initialDoses: empty ? const [] : null,
          simulatedDelay: Duration.zero,
          clock: clock,
        ),
      );
      final waterProvider = WaterProvider(
        MockWaterService(
          initialLogs: empty ? const [] : null,
          simulatedDelay: Duration.zero,
          clock: clock,
        ),
      );
      final exerciseProvider = ExerciseProvider(
        MockExerciseService(
          initialLogs: empty ? const [] : null,
          simulatedDelay: Duration.zero,
          clock: clock,
        ),
      );

      return _buildTrackApp(
        glucoseProvider: glucoseProvider,
        mealProvider: mealProvider,
        medicationProvider: medicationProvider,
        waterProvider: waterProvider,
        exerciseProvider: exerciseProvider,
        child: Scaffold(body: TrackScreen(referenceDate: wednesday)),
      );
    }

    testWidgets(
      'tapping past days switches timeline entries, pill label, and section title',
      (tester) async {
        await tester.pumpWidget(buildPinnedTrackApp());
        await tester.pumpAndSettle();

        // Initially Today (Wed Dec 9): 15 entries
        expect(
          find.descendant(
            of: find.byKey(const Key('track_today_pill')),
            matching: find.text('Today'),
          ),
          findsOneWidget,
        );
        expect(find.text("Today's log"), findsOneWidget);
        expect(find.text('15 entries'), findsOneWidget);
        expect(find.text('Oatmeal, berries & nuts'), findsOneWidget);

        // Tap Yesterday (Tue Dec 8 -> index 1): 4 glucose + 3 meals + 3 meds + 4 water + 1 exercise = 15
        await tester.tap(find.byKey(const Key('track_week_day_1')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('track_today_pill')),
            matching: find.text('Yesterday'),
          ),
          findsOneWidget,
        );
        expect(find.text("Yesterday's log"), findsOneWidget);
        expect(find.text('15 entries'), findsOneWidget);
        expect(find.text('Baked salmon & steamed broccoli'), findsOneWidget);
        expect(find.text('Cycle'), findsOneWidget);
        expect(find.text('132 mg/dL'), findsOneWidget);
        expect(find.text('Taken'), findsNWidgets(3));
        expect(find.text('Oatmeal, berries & nuts'), findsNothing);

        // Tap Mon Dec 7 (index 0): 4 glucose + 3 meals + 3 meds + 3 water + 1 exercise = 14
        await tester.tap(find.byKey(const Key('track_week_day_0')));
        await tester.pumpAndSettle();

        expect(
          find.descendant(
            of: find.byKey(const Key('track_today_pill')),
            matching: find.text('Mon, Dec 7'),
          ),
          findsOneWidget,
        );
        expect(find.text('Mon, Dec 7 log'), findsOneWidget);
        expect(find.text('14 entries'), findsOneWidget);
        expect(find.text('Spinach & feta egg omelet'), findsOneWidget);
        expect(find.text('Run'), findsOneWidget);
        expect(find.text('144 mg/dL'), findsOneWidget);
        expect(find.text('Baked salmon & steamed broccoli'), findsNothing);
      },
    );

    testWidgets(
      'selected-day, today-not-selected, past-unselected, and future pills render distinctly',
      (tester) async {
        await tester.pumpWidget(buildPinnedTrackApp());
        await tester.pumpAndSettle();

        final light = AppThemeColors.light;

        // Initially today (index 2) is selected -> solid bgPrimary + brand shadow, no border.
        final initialTodayContainer = tester.widget<Container>(
          find.byKey(const Key('track_week_today_pill')),
        );
        final initialTodayDec =
            initialTodayContainer.decoration! as BoxDecoration;
        expect(initialTodayDec.color, light.bgPrimary);
        expect(initialTodayDec.border, isNull);
        expect(initialTodayDec.boxShadow, isNotNull);

        // Tap Mon Dec 7 (index 0).
        await tester.tap(find.byKey(const Key('track_week_day_0')));
        await tester.pumpAndSettle();

        // 1) Selected past day (index 0): solid bgPrimary + shadow.
        final selectedContainer = tester.widget<Container>(
          find.descendant(
            of: find.byKey(const Key('track_week_day_0')),
            matching: find.byType(Container),
          ),
        );
        final selectedDec = selectedContainer.decoration! as BoxDecoration;
        expect(selectedDec.color, light.bgPrimary);
        expect(selectedDec.boxShadow, isNotNull);

        // 2) Today, not selected (index 2 / track_week_today_pill):
        //    bgPrimarySubtle + 1.5px borderBrand + textBrand number.
        final todayUnselectedContainer = tester.widget<Container>(
          find.byKey(const Key('track_week_today_pill')),
        );
        final todayUnselectedDec =
            todayUnselectedContainer.decoration! as BoxDecoration;
        expect(todayUnselectedDec.color, light.bgPrimarySubtle);
        expect(
          todayUnselectedDec.border,
          Border.all(color: light.borderBrand, width: 1.5),
        );
        expect(todayUnselectedDec.boxShadow, isNull);
        final todayNumText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('track_week_today_pill')),
            matching: find.text('9'),
          ),
        );
        expect(todayNumText.style?.color, light.textBrand);

        // 3) Past, unselected (index 1): transparent, no border, textPrimary number.
        final pastUnselectedContainer = tester.widget<Container>(
          find.descendant(
            of: find.byKey(const Key('track_week_day_1')),
            matching: find.byType(Container),
          ),
        );
        final pastUnselectedDec =
            pastUnselectedContainer.decoration! as BoxDecoration;
        expect(pastUnselectedDec.color, Colors.transparent);
        expect(pastUnselectedDec.border, isNull);
        final pastNumText = tester.widget<Text>(
          find.descendant(
            of: find.byKey(const Key('track_week_day_1')),
            matching: find.text('8'),
          ),
        );
        expect(pastNumText.style?.color, light.textPrimary);

        // 4) Future days (indices 3..6): disabled InkWell + 0.45 Opacity.
        for (var i = 3; i <= 6; i++) {
          final inkWell = tester.widget<InkWell>(
            find.byKey(Key('track_week_day_$i')),
          );
          expect(inkWell.onTap, isNull);
          final opacity = tester.widget<Opacity>(
            find.descendant(
              of: find.byKey(Key('track_week_day_$i')),
              matching: find.byType(Opacity),
            ),
          );
          expect(opacity.opacity, closeTo(0.45, 0.001));
        }
      },
    );

    testWidgets(
      'future days are disabled and tapping them does not change selection',
      (tester) async {
        await tester.pumpWidget(buildPinnedTrackApp());
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('track_week_day_4')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();

        expect(find.text("Today's log"), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('track_today_pill')),
            matching: find.text('Today'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'past day with no entries shows past-day empty copy while today keeps its copy',
      (tester) async {
        await tester.pumpWidget(buildPinnedTrackApp(empty: true));
        await tester.pumpAndSettle();

        expect(find.text('No entries logged yet today.'), findsOneWidget);

        await tester.tap(find.byKey(const Key('track_week_day_1')));
        await tester.pumpAndSettle();

        expect(find.text("Yesterday's log"), findsOneWidget);
        expect(find.text('0 entries'), findsOneWidget);
        expect(find.text('No entries logged for this day.'), findsOneWidget);
        expect(find.text('No entries logged yet today.'), findsNothing);
      },
    );

    testWidgets(
      'tapping the header pill returns to today when a past day is selected',
      (tester) async {
        await tester.pumpWidget(buildPinnedTrackApp());
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('track_week_day_0')));
        await tester.pumpAndSettle();
        expect(find.text('Mon, Dec 7 log'), findsOneWidget);

        await tester.tap(find.byKey(const Key('track_today_pill')));
        await tester.pumpAndSettle();

        expect(find.text("Today's log"), findsOneWidget);
        expect(
          find.descendant(
            of: find.byKey(const Key('track_today_pill')),
            matching: find.text('Today'),
          ),
          findsOneWidget,
        );
        expect(find.text('15 entries'), findsOneWidget);
        expect(find.text('Oatmeal, berries & nuts'), findsOneWidget);
      },
    );
  });
}
