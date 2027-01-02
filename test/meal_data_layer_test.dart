import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/utils/validators.dart';
import 'package:aims_diabetes/models/meal_model.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Meal models', () {
    test('MealLog fromJson, toJson, and copyWith round-trip cleanly', () {
      final json = {
        'id': 1,
        'user_id': 'u_1',
        'meal_type': 'Breakfast',
        'food_name': 'Oatmeal, berries & nuts',
        'carbs_g': 45,
        'calories': 320,
        'protein_g': 14,
        'fat_g': 12,
        'logged_at': '2026-11-27T08:45:00Z',
        'notes': 'Home-made',
      };

      final meal = MealLog.fromJson(json);
      expect(meal.id, 1);
      expect(meal.userId, 'u_1');
      expect(meal.mealType, 'Breakfast');
      expect(meal.foodName, 'Oatmeal, berries & nuts');
      expect(meal.carbsG, 45);
      expect(meal.calories, 320);
      expect(meal.proteinG, 14);
      expect(meal.fatG, 12);
      expect(meal.notes, 'Home-made');

      final serialized = meal.toJson();
      expect(serialized['meal_type'], 'Breakfast');
      expect(serialized['food_name'], 'Oatmeal, berries & nuts');
      expect(serialized['carbs_g'], 45);
      expect(serialized['calories'], 320);
      expect(serialized['protein_g'], 14);
      expect(serialized['fat_g'], 12);

      final cleared = meal.copyWith(
        clearProteinG: true,
        clearFatG: true,
        clearNotes: true,
      );
      expect(cleared.proteinG, isNull);
      expect(cleared.fatG, isNull);
      expect(cleared.notes, isNull);
      expect(cleared.toJson().containsKey('protein_g'), isFalse);
      expect(cleared.toJson().containsKey('fat_g'), isFalse);
    });

    test('MealDailySummary.empty() and progress clamping work as expected', () {
      const empty = MealDailySummary.empty();
      expect(empty.totalCalories, 0);
      expect(empty.totalCarbsG, 0);
      expect(empty.totalProteinG, 0);
      expect(empty.totalFatG, 0);
      expect(empty.carbsGoalG, 180);
      expect(empty.proteinGoalG, 90);
      expect(empty.fatGoalG, 60);
      expect(empty.mealsCount, 0);
      expect(empty.carbsProgress, 0.0);
      expect(empty.proteinProgress, 0.0);
      expect(empty.fatProgress, 0.0);

      const overGoal = MealDailySummary(
        totalCalories: 2400,
        totalCarbsG: 250,
        totalProteinG: 120,
        totalFatG: 80,
        mealsCount: 5,
      );
      expect(overGoal.carbsProgress, 1.0);
      expect(overGoal.proteinProgress, 1.0);
      expect(overGoal.fatProgress, 1.0);

      final roundTrip = MealDailySummary.fromJson(overGoal.toJson());
      expect(roundTrip.totalCalories, 2400);
      expect(roundTrip.totalCarbsG, 250);
      expect(roundTrip.mealsCount, 5);
    });
  });

  group('MockMealService', () {
    test(
      'seeded Option A meals return chronological Breakfast -> Lunch -> Snack and compute 910 kcal / 111g carbs / 68g protein / 42g fat',
      () async {
        final now = DateTime(2027, 5, 10, 17, 0);
        final service = MockMealService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final meals = await service.getTodayMeals();
        expect(meals, hasLength(3));

        expect(meals[0].mealType, 'Breakfast');
        expect(meals[0].foodName, 'Oatmeal, berries & nuts');
        expect(meals[0].carbsG, 45);
        expect(meals[0].calories, 320);

        expect(meals[1].mealType, 'Lunch');
        expect(meals[1].foodName, 'Grilled chicken salad');
        expect(meals[1].carbsG, 38);
        expect(meals[1].calories, 410);

        expect(meals[2].mealType, 'Snack');
        expect(meals[2].foodName, 'Greek yogurt & apple');
        expect(meals[2].carbsG, 28);
        expect(meals[2].calories, 180);

        for (var i = 0; i < meals.length; i++) {
          expect(meals[i].loggedAt.isAfter(now), isFalse);
          if (i > 0) {
            expect(
              meals[i].loggedAt.isBefore(meals[i - 1].loggedAt),
              isFalse,
            );
          }
        }

        final summary = await service.getDailySummary();
        expect(summary.totalCalories, 910);
        expect(summary.totalCarbsG, 111);
        expect(summary.totalProteinG, 68);
        expect(summary.totalFatG, 42);
        expect(summary.mealsCount, 3);
        expect(summary.carbsProgress, closeTo(111 / 180, 0.0001));
        expect(summary.proteinProgress, closeTo(68 / 90, 0.0001));
        expect(summary.fatProgress, closeTo(42 / 60, 0.0001));
      },
    );

    test(
      'seeded today meals always occur at or before now (never future) in Breakfast -> Lunch -> Snack order',
      () async {
        for (final now in [
          DateTime(2027, 5, 10, 8, 30),
          DateTime(2027, 5, 10, 0, 20),
          DateTime(2027, 5, 10, 17, 0),
        ]) {
          final service = MockMealService(
            simulatedDelay: Duration.zero,
            clock: () => now,
          );

          final meals = await service.getTodayMeals();
          expect(
            meals.map((m) => m.mealType).toList(),
            ['Breakfast', 'Lunch', 'Snack'],
          );
          for (final meal in meals) {
            expect(
              meal.loggedAt.isAfter(now),
              isFalse,
              reason: 'Seeded meal ${meal.mealType} should not be after $now',
            );
            expect(meal.loggedAt.year, now.year);
            expect(meal.loggedAt.month, now.month);
            expect(meal.loggedAt.day, now.day);
          }

          final summary = await service.getDailySummary();
          expect(summary.totalCalories, 910);
          expect(summary.totalCarbsG, 111);
        }
      },
    );

    test(
      'today-scoping excludes prior-day meals from getTodayMeals and getDailySummary',
      () async {
        final now = DateTime(2027, 5, 10, 14, 0);
        final service = MockMealService(
          simulatedDelay: Duration.zero,
          clock: () => now,
          initialMeals: [
            MealLog(
              id: 1,
              userId: 'u_1',
              mealType: 'Dinner',
              foodName: 'Yesterday pasta',
              carbsG: 70,
              calories: 600,
              proteinG: 20,
              fatG: 18,
              loggedAt: DateTime(2027, 5, 9, 19, 30),
            ),
            MealLog(
              id: 2,
              userId: 'u_1',
              mealType: 'Breakfast',
              foodName: 'Today eggs',
              carbsG: 10,
              calories: 250,
              proteinG: 18,
              fatG: 14,
              loggedAt: DateTime(2027, 5, 10, 8, 0),
            ),
          ],
        );

        final todayMeals = await service.getTodayMeals();
        expect(todayMeals, hasLength(1));
        expect(todayMeals.single.foodName, 'Today eggs');

        final summary = await service.getDailySummary();
        expect(summary.totalCalories, 250);
        expect(summary.totalCarbsG, 10);
        expect(summary.totalProteinG, 18);
        expect(summary.totalFatG, 14);
        expect(summary.mealsCount, 1);
      },
    );

    test(
      'addMeal persists new meal (with optional null protein/fat) and recomputes summary',
      () async {
        final now = DateTime(2027, 5, 10, 19, 30);
        final service = MockMealService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final added = await service.addMeal(
          mealType: 'Dinner',
          foodName: 'Baked salmon & quinoa',
          carbsG: 34,
          calories: 330,
        );

        expect(added.mealType, 'Dinner');
        expect(added.proteinG, isNull);
        expect(added.fatG, isNull);
        expect(added.loggedAt, now);

        final meals = await service.getTodayMeals();
        expect(meals, hasLength(4));
        expect(meals.last.foodName, 'Baked salmon & quinoa');

        final summary = await service.getDailySummary();
        expect(summary.totalCalories, 1240);
        expect(summary.totalCarbsG, 145);
        expect(summary.totalProteinG, 68);
        expect(summary.totalFatG, 42);
        expect(summary.mealsCount, 4);
      },
    );

    test('deleteMeal removes meal and recomputes daily summary', () async {
      final service = MockMealService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2027, 5, 10, 17, 0),
      );

      // Delete Snack (id: 3 -> 180 kcal, 28g carbs, 12g protein, 6g fat)
      await service.deleteMeal(3);

      final meals = await service.getTodayMeals();
      expect(meals, hasLength(2));

      final summary = await service.getDailySummary();
      expect(summary.totalCalories, 730);
      expect(summary.totalCarbsG, 83);
      expect(summary.totalProteinG, 56);
      expect(summary.totalFatG, 36);
      expect(summary.mealsCount, 2);
    });

    test('empty store returns empty list and zeroed summary', () async {
      final service = MockMealService(
        initialMeals: const [],
        simulatedDelay: Duration.zero,
      );

      expect(await service.getTodayMeals(), isEmpty);

      final summary = await service.getDailySummary();
      expect(summary.totalCalories, 0);
      expect(summary.totalCarbsG, 0);
      expect(summary.totalProteinG, 0);
      expect(summary.totalFatG, 0);
      expect(summary.mealsCount, 0);
      expect(summary.carbsProgress, 0.0);
    });

    test('simulateError throws ApiException on all operations', () async {
      final service = MockMealService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Meal service unavailable',
      );

      await expectLater(
        service.getTodayMeals(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Meal service unavailable',
          ),
        ),
      );
      await expectLater(
        service.getDailySummary(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.addMeal(
          mealType: 'Snack',
          foodName: 'Apple',
          carbsG: 20,
          calories: 95,
        ),
        throwsA(isA<ApiException>()),
      );
      await expectLater(service.deleteMeal(1), throwsA(isA<ApiException>()));
    });
  });

  group('AppValidators.mealLoggedAt', () {
    final now = DateTime(2026, 11, 30, 12, 0);

    test('accepts now and any past timestamp (no past limit)', () {
      expect(AppValidators.mealLoggedAt(now, now: now), isNull);
      expect(
        AppValidators.mealLoggedAt(
          now.subtract(const Duration(hours: 2)),
          now: now,
        ),
        isNull,
      );
      expect(
        AppValidators.mealLoggedAt(
          now.subtract(const Duration(days: 30)),
          now: now,
        ),
        isNull,
      );
    });

    test('rejects future timestamps with friendly error', () {
      expect(
        AppValidators.mealLoggedAt(
          now.add(const Duration(minutes: 1)),
          now: now,
        ),
        AppValidators.mealFutureTimeError,
      );
      expect(
        AppValidators.mealLoggedAt(
          now.add(const Duration(hours: 3)),
          now: now,
        ),
        AppValidators.mealFutureTimeError,
      );
    });
  });
}
