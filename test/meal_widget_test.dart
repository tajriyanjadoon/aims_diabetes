import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/meal_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/meals/add_meal_screen.dart';
import 'package:aims_diabetes/screens/meals/meal_screen.dart';
import 'package:aims_diabetes/screens/vision_ai/vision_screen.dart';
import 'package:aims_diabetes/screens/medication/medication_screen.dart';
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

Widget _wrapWithMealProvider(
  MealProvider provider,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<MealProvider>.value(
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
  group('MealScreen widget tests', () {
    testWidgets(
      'populated state renders 910 kcal nutrition hero (111/180, 68/90, 42/60) and 3 meals',
      (tester) async {
        final service = MockMealService(simulatedDelay: Duration.zero);
        final provider = MealProvider(service);

        await tester.pumpWidget(
          _wrapWithMealProvider(provider, const MealScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Meals'), findsOneWidget);
        expect(find.byKey(const Key('meal_today_pill')), findsOneWidget);

        // Hero nutrition card
        expect(find.byKey(const Key('meal_nutrition_card')), findsOneWidget);
        expect(find.text("Today's nutrition"), findsOneWidget);
        expect(find.text('910'), findsOneWidget);
        expect(find.text('kcal'), findsOneWidget);
        expect(find.text('111 g'), findsOneWidget);
        expect(find.text('/ 180 g'), findsOneWidget);
        expect(find.text('68 g'), findsOneWidget);
        expect(find.text('/ 90 g'), findsOneWidget);
        expect(find.text('42 g'), findsOneWidget);
        expect(find.text('/ 60 g'), findsOneWidget);

        // Today's meals list (3 meals)
        expect(find.text("Today's meals"), findsOneWidget);
        expect(find.text('3 logged'), findsOneWidget);
        expect(find.text('Oatmeal, berries & nuts'), findsOneWidget);
        expect(find.text('Grilled chicken salad'), findsOneWidget);
        expect(find.text('Greek yogurt & apple'), findsOneWidget);
        expect(find.byKey(const Key('meal_add_button')), findsOneWidget);
      },
    );

    testWidgets(
      'empty state renders EmptyState with "+ Add meal" CTA',
      (tester) async {
        final service = MockMealService(
          initialMeals: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = MealProvider(service);

        await tester.pumpWidget(
          _wrapWithMealProvider(provider, const MealScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('No meals logged yet'), findsOneWidget);
        expect(find.text('+ Add meal'), findsOneWidget);
        expect(find.byKey(const Key('meal_add_button')), findsNothing);
      },
    );
  });

  group('AddMealScreen validation & save flow', () {
    testWidgets(
      'rejects empty fields and opens VisionScreen on Scan food with camera',
      (tester) async {
        final service = MockMealService(
          initialMeals: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = MealProvider(service);

        await tester.pumpWidget(
          _wrapWithMealProvider(provider, const AddMealScreen()),
        );

        // Scan food opens VisionScreen (then pop back to test form validation)
        await tester.tap(find.byKey(const Key('add_meal_scan_button')));
        await tester.pumpAndSettle();
        expect(find.byType(VisionScreen), findsOneWidget);
        await tester.tap(find.byKey(const Key('vision_back_button')));
        await tester.pumpAndSettle();

        // Empty submission rejected
        await tester.tap(find.byKey(const Key('add_meal_save_button')));
        await tester.pump();
        expect(find.text('Enter a food name'), findsOneWidget);
        expect(find.text('Enter carbs'), findsOneWidget);
        expect(find.text('Enter calories'), findsOneWidget);
        expect(provider.todayMeals, isEmpty);
      },
    );

    testWidgets(
      'valid save from MealScreen adds meal, pops back, and updates nutrition totals',
      (tester) async {
        final service = MockMealService(simulatedDelay: Duration.zero);
        final provider = MealProvider(service);

        await tester.pumpWidget(
          _wrapWithMealProvider(provider, const MealScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('meal_add_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AddMealScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('meal_type_dinner')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('add_meal_food_name_field')),
          'Baked salmon & quinoa',
        );
        await tester.enterText(
          find.byKey(const Key('add_meal_carbs_field')),
          '34',
        );
        await tester.enterText(
          find.byKey(const Key('add_meal_calories_field')),
          '330',
        );
        await tester.tap(find.byKey(const Key('add_meal_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Meal added'), findsOneWidget);
        expect(find.byType(MealScreen), findsOneWidget);
        expect(provider.mealsCount, 4);
        expect(provider.totalCalories, 1240);
        expect(provider.totalCarbsG, 145);
        expect(find.text('Baked salmon & quinoa'), findsOneWidget);
        expect(find.text('1,240'), findsOneWidget);
        expect(find.text('145 g'), findsOneWidget);
        expect(find.text('4 logged'), findsOneWidget);
      },
    );
  });

  group('Dashboard & MainShell meal integration', () {
    Widget buildShellApp(MealProvider mealProvider) {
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
      final exerciseProvider = ExerciseProvider(
        MockExerciseService(simulatedDelay: Duration.zero),
      );
      final medicationProvider = MedicationProvider(
        MockMedicationService(simulatedDelay: Duration.zero),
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
          ChangeNotifierProvider<MedicationProvider>.value(
            value: medicationProvider,
          ),
          ChangeNotifierProvider<MealProvider>.value(value: mealProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const MainShell(),
        ),
      );
    }

    testWidgets(
      'live "Log your lunch" reminder appears when no Lunch is logged, opens MealScreen on tap, and clears after logging Lunch via FAB',
      (tester) async {
        final now = DateTime.now();
        final breakfastOnly = MealLog(
          id: 1,
          userId: 'mock_user_1',
          mealType: 'Breakfast',
          foodName: 'Oatmeal, berries & nuts',
          carbsG: 45,
          calories: 320,
          loggedAt: DateTime(now.year, now.month, now.day, 8, 45),
        );
        final mealProvider = MealProvider(
          MockMealService(
            initialMeals: [breakfastOnly],
            simulatedDelay: Duration.zero,
          ),
        );

        await tester.pumpWidget(buildShellApp(mealProvider));
        await tester.pumpAndSettle();

        // Scroll down so RemindersCard sits clearly above the bottom bar/FAB
        // (accounting for the 2x2 SummarySection height).
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -460),
        );
        await tester.pumpAndSettle();

        // "Log your lunch" is shown because no Lunch is logged yet.
        expect(find.text('Log your lunch'), findsOneWidget);

        // Tapping the meal reminder opens MealScreen.
        await tester.tap(find.text('Log your lunch'));
        await tester.pumpAndSettle();
        expect(find.byType(MealScreen), findsOneWidget);

        // Pop back to Home.
        await tester.tap(find.byKey(const Key('meal_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(MainShell), findsOneWidget);

        // Tapping the medication reminder opens MedicationScreen.
        await tester.tap(find.text('Metformin 500 mg'));
        await tester.pumpAndSettle();
        expect(find.byType(MedicationScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('medication_back_button')));
        await tester.pumpAndSettle();

        // Open FAB -> "Log Meal" -> AddMealScreen, log a Lunch -> clears reminder!
        await tester.tap(find.byKey(const Key('main_shell_fab')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Log Meal'));
        await tester.pumpAndSettle();
        expect(find.byType(AddMealScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('meal_type_lunch')));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('add_meal_food_name_field')),
          'Grilled chicken salad',
        );
        await tester.enterText(
          find.byKey(const Key('add_meal_carbs_field')),
          '38',
        );
        await tester.enterText(
          find.byKey(const Key('add_meal_calories_field')),
          '410',
        );
        await tester.tap(find.byKey(const Key('add_meal_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(MainShell), findsOneWidget);
        expect(find.text('Log your lunch'), findsNothing);
      },
    );

    testWidgets(
      'Home "Meals" summary tile reflects MealProvider calories and opens MealScreen on tap',
      (tester) async {
        final mealProvider = MealProvider(
          MockMealService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(buildShellApp(mealProvider));
        await tester.pumpAndSettle();

        // Scroll slightly so row 2 of the 2x2 summary grid is clear of the FAB.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dashboard_meal_tile')), findsOneWidget);
        expect(find.text('910'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard_meal_tile')));
        await tester.pumpAndSettle();
        expect(find.byType(MealScreen), findsOneWidget);
      },
    );
  });
}
