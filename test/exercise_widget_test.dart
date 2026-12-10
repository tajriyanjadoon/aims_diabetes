import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/exercise/exercise_screen.dart';
import 'package:aims_diabetes/screens/exercise/log_workout_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapWithExerciseProvider(
  ExerciseProvider provider,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<ExerciseProvider>.value(
    value: provider,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: child,
    ),
  );
}

void main() {
  group('ExerciseScreen widget tests', () {
    testWidgets(
      'populated state renders hero summary card (42 min / Goal 60 / 320 kcal), weekly chart, and today activity list',
      (tester) async {
        final service = MockExerciseService(
          simulatedDelay: Duration.zero,
        );
        final provider = ExerciseProvider(service);

        await tester.pumpWidget(
          _wrapWithExerciseProvider(provider, const ExerciseScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Exercise'), findsOneWidget);
        expect(find.byKey(const Key('exercise_today_pill')), findsOneWidget);

        // Hero summary card
        expect(find.byKey(const Key('exercise_summary_card')), findsOneWidget);
        expect(find.text('42'), findsOneWidget);
        expect(find.text('min active'), findsOneWidget);
        expect(find.text('Goal 60 min · 320 kcal burned'), findsOneWidget);
        expect(find.text('70%'), findsOneWidget);

        // Weekly bar chart
        expect(
          find.byKey(const Key('exercise_weekly_chart_card')),
          findsOneWidget,
        );
        expect(find.text('This week'), findsOneWidget);
        expect(
          find.byKey(const Key('exercise_weekly_bars_row')),
          findsOneWidget,
        );

        // Today's activity list + sticky button
        expect(find.text("Today's activity"), findsOneWidget);
        expect(
          find.byKey(const Key('exercise_today_logs_card')),
          findsOneWidget,
        );
        expect(find.text('Walk'), findsOneWidget);
        expect(find.text('Yoga'), findsOneWidget);
        expect(
          find.byKey(const Key('exercise_log_workout_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'empty state renders EmptyState with "+ Log workout" CTA',
      (tester) async {
        final service = MockExerciseService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = ExerciseProvider(service);

        await tester.pumpWidget(
          _wrapWithExerciseProvider(provider, const ExerciseScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('No workouts logged yet'), findsOneWidget);
        expect(find.text('+ Log workout'), findsOneWidget);
        expect(
          find.byKey(const Key('exercise_log_workout_button')),
          findsNothing,
        );
      },
    );
  });

  group('LogWorkoutScreen validation & save flow', () {
    testWidgets(
      'rejects empty/out-of-range duration and out-of-range calories without adding to provider',
      (tester) async {
        final service = MockExerciseService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = ExerciseProvider(service);

        await tester.pumpWidget(
          _wrapWithExerciseProvider(provider, const LogWorkoutScreen()),
        );

        // 1) Empty duration
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pump();
        expect(find.text('Enter a duration'), findsOneWidget);
        expect(provider.todayLogs, isEmpty);

        // 2) Below minimum duration (< 1 min)
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '0',
        );
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pump();
        expect(
          find.text('Duration must be between 1 and 600 min'),
          findsOneWidget,
        );
        expect(provider.todayLogs, isEmpty);

        // 3) Above maximum duration (> 600 min)
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '700',
        );
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pump();
        expect(
          find.text('Duration must be between 1 and 600 min'),
          findsOneWidget,
        );
        expect(provider.todayLogs, isEmpty);

        // 4) Valid duration + out-of-range calories (> 5000 kcal)
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '30',
        );
        await tester.enterText(
          find.byKey(const Key('log_workout_calories_field')),
          '6000',
        );
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pump();
        expect(
          find.text('Calories must be between 0 and 5000 kcal'),
          findsOneWidget,
        );
        expect(provider.todayLogs, isEmpty);
      },
    );

    testWidgets(
      'valid save from ExerciseScreen adds workout, pops back, and updates minutes/calories',
      (tester) async {
        final service = MockExerciseService(
          simulatedDelay: Duration.zero,
        );
        final provider = ExerciseProvider(service);

        await tester.pumpWidget(
          _wrapWithExerciseProvider(provider, const ExerciseScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('exercise_log_workout_button')));
        await tester.pumpAndSettle();
        expect(find.byType(LogWorkoutScreen), findsOneWidget);

        // Pick Run, enter 25 min + 210 kcal, select High intensity, and save
        await tester.tap(find.byKey(const Key('log_workout_activity_run')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '25',
        );
        await tester.enterText(
          find.byKey(const Key('log_workout_calories_field')),
          '210',
        );
        await tester.tap(find.byKey(const Key('exercise_intensity_high')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Workout added'), findsOneWidget);
        expect(find.byType(ExerciseScreen), findsOneWidget);
        expect(provider.summary.todayMinutes, 67);
        expect(provider.summary.todayCalories, 530);
        expect(provider.summary.goalMet, isTrue);
        expect(find.text('Run'), findsOneWidget);
        expect(find.text('67'), findsOneWidget);
        expect(find.text('Goal 60 min · 530 kcal burned'), findsOneWidget);
        expect(
          find.byKey(const Key('exercise_goal_done_indicator')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'accepts empty optional calories and saves workout cleanly',
      (tester) async {
        final service = MockExerciseService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = ExerciseProvider(service);

        await tester.pumpWidget(
          _wrapWithExerciseProvider(provider, const LogWorkoutScreen()),
        );

        await tester.tap(find.byKey(const Key('log_workout_activity_cycle')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '20',
        );
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pumpAndSettle();

        expect(provider.todayLogs, hasLength(1));
        expect(provider.todayLogs.first.activity, 'Cycle');
        expect(provider.todayLogs.first.durationMin, 20);
        expect(provider.todayLogs.first.calories, isNull);
        expect(provider.todayLogs.first.intensity, 'Moderate');
      },
    );
  });

  group('Dashboard & MainShell exercise integration', () {
    Widget buildShellApp(ExerciseProvider exerciseProvider) {
      final authProvider = AuthProvider(MockAuthService());
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );
      final waterProvider = WaterProvider(
        MockWaterService(simulatedDelay: Duration.zero),
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider,
          ),
          ChangeNotifierProvider<GlucoseProvider>.value(value: glucoseProvider),
          ChangeNotifierProvider<WaterProvider>.value(value: waterProvider),
          ChangeNotifierProvider<ExerciseProvider>.value(
            value: exerciseProvider,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const MainShell(),
        ),
      );
    }

    testWidgets(
      'Home Exercise tile reflects ExerciseProvider and opens ExerciseScreen on tap',
      (tester) async {
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(
            simulatedDelay: Duration.zero,
          ),
        );

        await tester.pumpWidget(buildShellApp(exerciseProvider));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dashboard_exercise_tile')), findsOneWidget);
        expect(find.text('42'), findsOneWidget);

        // Scroll slightly so the middle Exercise tile sits clear of the
        // center-docked FAB in the default 800x600 test viewport.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -160),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('dashboard_exercise_tile')));
        await tester.pumpAndSettle();

        expect(find.byType(ExerciseScreen), findsOneWidget);
      },
    );

    testWidgets(
      'FAB Quick Add "Log Exercise" opens LogWorkoutScreen and updates Home Exercise tile on save',
      (tester) async {
        final exerciseProvider = ExerciseProvider(
          MockExerciseService(
            simulatedDelay: Duration.zero,
          ),
        );

        await tester.pumpWidget(buildShellApp(exerciseProvider));
        await tester.pumpAndSettle();

        expect(find.text('42'), findsOneWidget);

        await tester.tap(find.byKey(const Key('main_shell_fab')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Log Exercise'));
        await tester.pumpAndSettle();
        expect(find.byType(LogWorkoutScreen), findsOneWidget);

        // Log 20 min Walk -> 42 + 20 = 62 min on Home!
        await tester.enterText(
          find.byKey(const Key('log_workout_duration_field')),
          '20',
        );
        await tester.tap(find.byKey(const Key('log_workout_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(MainShell), findsOneWidget);
        expect(find.text('62'), findsOneWidget);
      },
    );
  });
}
