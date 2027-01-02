import 'package:aims_diabetes/models/meal_model.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/services/meal_service.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counting wrapper used to verify [MealProvider]'s duplicate-request guard.
class _CountingMealService implements MealService {
  _CountingMealService(this._inner);

  final MealService _inner;
  int getTodayMealsCalls = 0;

  @override
  Future<List<MealLog>> getTodayMeals() {
    getTodayMealsCalls++;
    return _inner.getTodayMeals();
  }

  @override
  Future<List<MealLog>> getRecentMeals() => _inner.getRecentMeals();

  @override
  Future<MealLog> addMeal({
    required String mealType,
    required String foodName,
    required int carbsG,
    required int calories,
    int? proteinG,
    int? fatG,
    DateTime? loggedAt,
    String? notes,
  }) =>
      _inner.addMeal(
        mealType: mealType,
        foodName: foodName,
        carbsG: carbsG,
        calories: calories,
        proteinG: proteinG,
        fatG: fatG,
        loggedAt: loggedAt,
        notes: notes,
      );

  @override
  Future<void> deleteMeal(int id) => _inner.deleteMeal(id);

  @override
  Future<MealDailySummary> getDailySummary() => _inner.getDailySummary();
}

void main() {
  group('MealProvider', () {
    test(
      'initial load populates todayMeals, summary (910 kcal, 3 meals), and hasLoaded',
      () async {
        final service = MockMealService(simulatedDelay: Duration.zero);
        final provider = MealProvider(service);

        expect(provider.hasLoaded, isFalse);
        expect(provider.isEmpty, isTrue);

        await provider.loadToday();

        expect(provider.isLoading, isFalse);
        expect(provider.hasLoaded, isTrue);
        expect(provider.isEmpty, isFalse);
        expect(provider.errorMessage, isNull);
        expect(provider.todayMeals, hasLength(3));
        expect(provider.totalCalories, 910);
        expect(provider.totalCarbsG, 111);
        expect(provider.totalProteinG, 68);
        expect(provider.totalFatG, 42);
        expect(provider.mealsCount, 3);
      },
    );

    test('simulateError sets errorMessage without crashing', () async {
      final service = MockMealService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Meal network error',
      );
      final provider = MealProvider(service);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, 'Meal network error');
      expect(provider.todayMeals, isEmpty);
    });

    test(
      'addMeal toggles isSaving, returns true, and refreshes todayMeals + summary',
      () async {
        final service = MockMealService(simulatedDelay: Duration.zero);
        final provider = MealProvider(service);
        await provider.loadToday();

        final savingStates = <bool>[];
        provider.addListener(() => savingStates.add(provider.isSaving));

        final ok = await provider.addMeal(
          mealType: 'Dinner',
          foodName: 'Baked salmon & quinoa',
          carbsG: 34,
          calories: 330,
        );

        expect(ok, isTrue);
        expect(savingStates, contains(true));
        expect(provider.isSaving, isFalse);
        expect(provider.todayMeals, hasLength(4));
        expect(provider.totalCalories, 1240);
        expect(provider.totalCarbsG, 145);
        expect(provider.mealsCount, 4);
      },
    );

    test(
      'addMeal surfaces ApiException message and returns false on error',
      () async {
        final service = MockMealService(
          simulatedDelay: Duration.zero,
          simulateError: true,
          simulatedErrorMessage: 'Failed to log meal',
        );
        final provider = MealProvider(service);

        final ok = await provider.addMeal(
          mealType: 'Snack',
          foodName: 'Apple',
          carbsG: 20,
          calories: 95,
        );

        expect(ok, isFalse);
        expect(provider.isSaving, isFalse);
        expect(provider.errorMessage, 'Failed to log meal');
      },
    );

    test('deleteMeal removes meal and refreshes todayMeals + summary', () async {
      final service = MockMealService(simulatedDelay: Duration.zero);
      final provider = MealProvider(service);
      await provider.loadToday();

      final snack = provider.todayMeals.firstWhere(
        (m) => m.mealType == 'Snack',
      );
      final ok = await provider.deleteMeal(snack.id);

      expect(ok, isTrue);
      expect(provider.todayMeals, hasLength(2));
      expect(provider.totalCalories, 730);
      expect(provider.totalCarbsG, 83);
      expect(provider.mealsCount, 2);
    });

    test(
      'hasMealType checks today meals case-insensitively and updates after logging',
      () async {
        final service = MockMealService(simulatedDelay: Duration.zero);
        final provider = MealProvider(service);
        await provider.loadToday();

        expect(provider.hasMealType('Lunch'), isTrue);
        expect(provider.hasMealType('lunch'), isTrue);
        expect(provider.hasMealType('Breakfast'), isTrue);
        expect(provider.hasMealType('Dinner'), isFalse);

        await provider.addMeal(
          mealType: 'Dinner',
          foodName: 'Grilled fish & veggies',
          carbsG: 25,
          calories: 380,
        );

        expect(provider.hasMealType('Dinner'), isTrue);
      },
    );

    test('clear resets all cached state for logout', () async {
      final service = MockMealService(simulatedDelay: Duration.zero);
      final provider = MealProvider(service);
      await provider.loadToday();

      expect(provider.hasLoaded, isTrue);
      expect(provider.todayMeals, isNotEmpty);

      provider.clear();

      expect(provider.isLoading, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.todayMeals, isEmpty);
      expect(provider.totalCalories, 0);
      expect(provider.mealsCount, 0);
    });

    test(
      'duplicate-request guard prevents concurrent and redundant loads',
      () async {
        final counting = _CountingMealService(
          MockMealService(simulatedDelay: const Duration(milliseconds: 20)),
        );
        final provider = MealProvider(counting);

        await Future.wait([provider.loadToday(), provider.loadToday()]);
        expect(counting.getTodayMealsCalls, 1);

        await provider.loadToday();
        expect(counting.getTodayMealsCalls, 1);

        await provider.loadToday(refresh: true);
        expect(counting.getTodayMealsCalls, 2);
      },
    );
  });
}
