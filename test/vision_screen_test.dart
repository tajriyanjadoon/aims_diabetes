import 'dart:async';

import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/vision_model.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/vision_provider.dart';
import 'package:aims_diabetes/screens/meals/add_meal_screen.dart';
import 'package:aims_diabetes/screens/vision_ai/vision_screen.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:aims_diabetes/services/mock_vision_service.dart';
import 'package:aims_diabetes/services/vision_service.dart';
import 'package:aims_diabetes/widgets/common/state_views.dart';
import 'package:aims_diabetes/widgets/dashboard/quick_actions_row.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _ControllableVisionService implements VisionService {
  _ControllableVisionService(this._delegate);

  final MockVisionService _delegate;
  Completer<void>? gate;
  bool shouldFail = false;
  int calls = 0;

  @override
  Future<VisionScanResult> analyzeMeal() async {
    calls++;
    if (gate != null) await gate!.future;
    if (shouldFail) {
      throw Exception('Simulated scan error');
    }
    return _delegate.analyzeMeal();
  }
}

void main() {
  final clockNow = DateTime.now().subtract(const Duration(minutes: 5));

  VisionProvider createVisionProvider({bool simulateError = false}) {
    return VisionProvider(
      MockVisionService(
        simulatedDelay: Duration.zero,
        simulateError: simulateError,
        simulatedErrorMessage: 'Could not analyze meal photo',
        clock: () => clockNow,
      ),
    );
  }

  MealProvider createMealProvider() {
    return MealProvider(
      MockMealService(
        initialMeals: const [],
        simulatedDelay: Duration.zero,
        clock: () => clockNow,
      ),
    );
  }

  group('VisionScreen.inferMealType', () {
    test('infers Breakfast, Lunch, Dinner, and Snack from local hour', () {
      final today = DateTime.now();
      expect(
        VisionScreen.inferMealType(DateTime(today.year, today.month, today.day, 8, 0)),
        'Breakfast',
      );
      expect(
        VisionScreen.inferMealType(DateTime(today.year, today.month, today.day, 13, 0)),
        'Lunch',
      );
      expect(
        VisionScreen.inferMealType(DateTime(today.year, today.month, today.day, 19, 0)),
        'Dinner',
      );
      expect(
        VisionScreen.inferMealType(DateTime(today.year, today.month, today.day, 22, 30)),
        'Snack',
      );
    });
  });

  group('VisionScreen', () {
    testWidgets(
      'starts idle, transitions through scanning to result, and renders full Figma breakdown',
      (tester) async {
        final spy = _ControllableVisionService(
          MockVisionService(
            simulatedDelay: Duration.zero,
            clock: () => clockNow,
          ),
        );
        spy.gate = Completer<void>();
        final visionProvider = VisionProvider(spy);

        await tester.pumpWidget(
          ChangeNotifierProvider<VisionProvider>.value(
            value: visionProvider,
            child: MaterialApp(
              theme: AppTheme.light,
              home: const VisionScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Starts in idle (no auto-scan)
        expect(spy.calls, 0);
        expect(find.text('Vision AI'), findsOneWidget);
        expect(find.byKey(const Key('vision_viewfinder_idle')), findsOneWidget);
        expect(find.text('Position your meal in frame'), findsOneWidget);
        expect(find.byKey(const Key('vision_scan_button')), findsOneWidget);

        // Tap Scan meal -> scanning state
        await tester.tap(find.byKey(const Key('vision_scan_button')));
        await tester.pump();

        expect(
          find.byKey(const Key('vision_viewfinder_scanning')),
          findsOneWidget,
        );
        expect(find.byKey(const Key('vision_analyzing_pill')), findsOneWidget);
        expect(find.byType(SkeletonLoader), findsOneWidget);

        // Complete scan -> result state
        spy.gate!.complete();
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('vision_viewfinder_analyzed')),
          findsOneWidget,
        );
        expect(find.text('Analyzed'), findsOneWidget);
        expect(find.text('Grilled chicken salad'), findsOneWidget);
        expect(find.text('Detected with 94% confidence'), findsOneWidget);
        expect(find.text('Estimated nutrition'), findsOneWidget);
        expect(find.text('410'), findsOneWidget);
        expect(find.text('32'), findsOneWidget);
        expect(find.text('38'), findsOneWidget);
        expect(find.text('14'), findsOneWidget);
        expect(find.text('Low glycemic load'), findsOneWidget);
        expect(
          find.text('Unlikely to spike your glucose sharply'),
          findsOneWidget,
        );
        expect(
          find.text('AI estimate — please verify portion sizes.'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('vision_add_meal_button')), findsOneWidget);
      },
    );

    testWidgets('"Scan again" re-scans and rotates to the next detection',
        (tester) async {
      final visionProvider = createVisionProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<VisionProvider>.value(
          value: visionProvider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const VisionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('vision_scan_button')));
      await tester.pumpAndSettle();
      expect(find.text('Grilled chicken salad'), findsOneWidget);

      await tester.tap(find.byKey(const Key('vision_scan_again_button')));
      await tester.pumpAndSettle();
      expect(find.text('Oatmeal with berries & almonds'), findsOneWidget);
      expect(find.text('Moderate glycemic load'), findsOneWidget);
    });

    testWidgets(
      '"Add to meal log" logs full macros into MealProvider and pops back',
      (tester) async {
        final visionProvider = createVisionProvider();
        final mealProvider = createMealProvider();
        await mealProvider.loadToday();
        expect(mealProvider.todayMeals, isEmpty);

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<VisionProvider>.value(
                value: visionProvider,
              ),
              ChangeNotifierProvider<MealProvider>.value(value: mealProvider),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const Key('open_vision_btn'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const VisionScreen(),
                          ),
                        );
                      },
                      child: const Text('Root'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_vision_btn')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vision_scan_button')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('vision_add_meal_button')));
        await tester.pumpAndSettle();

        expect(find.text('Root'), findsOneWidget);
        expect(find.text('Meal added to log'), findsOneWidget);
        expect(mealProvider.todayMeals, hasLength(1));

        final logged = mealProvider.todayMeals.first;
        expect(logged.foodName, 'Grilled chicken salad');
        expect(logged.calories, 410);
        expect(logged.carbsG, 32);
        expect(logged.proteinG, 38);
        expect(logged.fatG, 14);
        expect(logged.notes, 'Logged via Vision AI');
        expect(
          ['Breakfast', 'Lunch', 'Dinner', 'Snack'],
          contains(logged.mealType),
        );
      },
    );

    testWidgets('error state shows ErrorState and "Try Again" retries scan',
        (tester) async {
      final spy = _ControllableVisionService(
        MockVisionService(
          simulatedDelay: Duration.zero,
          clock: () => clockNow,
        ),
      )..shouldFail = true;
      final visionProvider = VisionProvider(spy);

      await tester.pumpWidget(
        ChangeNotifierProvider<VisionProvider>.value(
          value: visionProvider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const VisionScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('vision_scan_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);

      spy.shouldFail = false;
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();

      expect(find.text('Grilled chicken salad'), findsOneWidget);
    });

    testWidgets(
      'renders gracefully without VisionProvider (ProviderNotFoundException guard)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const VisionScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Vision AI'), findsOneWidget);
        expect(find.text('Vision AI unavailable'), findsOneWidget);
      },
    );
  });

  group('Vision AI entry points', () {
    testWidgets('QuickActionsRow "Scan Meal" pushes VisionScreen',
        (tester) async {
      final visionProvider = createVisionProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<VisionProvider>.value(
          value: visionProvider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: QuickActionsRow()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Scan Meal'));
      await tester.pumpAndSettle();

      expect(find.byType(VisionScreen), findsOneWidget);
      expect(find.text('Position your meal in frame'), findsOneWidget);
    });

    testWidgets('AddMealScreen "Scan food with camera" pushes VisionScreen',
        (tester) async {
      final visionProvider = createVisionProvider();
      final mealProvider = createMealProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<VisionProvider>.value(value: visionProvider),
            ChangeNotifierProvider<MealProvider>.value(value: mealProvider),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const AddMealScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final scanCta = find.text('Scan food with camera');
      await tester.ensureVisible(scanCta);
      await tester.pumpAndSettle();
      await tester.tap(scanCta);
      await tester.pumpAndSettle();

      expect(find.byType(VisionScreen), findsOneWidget);
      expect(find.text('Position your meal in frame'), findsOneWidget);
    });
  });
}
