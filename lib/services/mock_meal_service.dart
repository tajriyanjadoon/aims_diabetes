import '../core/dummy_data/dummy_meals.dart';
import '../core/network/api_exception.dart';
import '../models/meal_model.dart';
import 'meal_service.dart';

/// Offline in-memory implementation of [MealService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Initializes from [dummyMealsJson] via [MealLog.fromJson] unless
///   [initialMeals] is supplied (e.g. `const []` to test empty states).
/// - Shifts seeded meal dates relative to [clock] (`DateTime.now` default) so
///   today's meals remain valid on any calendar date.
/// - Dynamically computes [MealDailySummary] from today's in-memory meals.
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockMealService implements MealService {
  MockMealService({
    List<MealLog>? initialMeals,
    this.carbsGoalG = MealDailySummary.defaultCarbsGoalG,
    this.proteinGoalG = MealDailySummary.defaultProteinGoalG,
    this.fatGoalG = MealDailySummary.defaultFatGoalG,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load meal data. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _store = initialMeals != null
            ? List<MealLog>.of(initialMeals)
            : _seedRelativeMeals((clock ?? DateTime.now)().toLocal()) {
    _nextId = _store.isEmpty
        ? 1
        : _store.map((m) => m.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Daily carbohydrate target in grams (default `180`).
  final int carbsGoalG;

  /// Daily protein target in grams (default `90`).
  final int proteinGoalG;

  /// Daily fat target in grams (default `60`).
  final int fatGoalG;

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<MealLog> _store;
  late int _nextId;

  /// Parses [dummyMealsJson] (today) and [dummyMealsHistoryJson] (prior 6 days)
  /// via [MealLog.fromJson] and shifts each entry's calendar date relative to
  /// [now]'s local day so seeded meals remain valid on any date.
  ///
  /// Today's meals (`dayDelta == 0`) are placed in the recent past relative
  /// to [now] (clamped inside today's calendar day) so today's meals never
  /// show a future timestamp while preserving chronological meal order
  /// (`Breakfast -> Lunch -> Snack`).
  static List<MealLog> _seedRelativeMeals(DateTime now) {
    final parsed = [
      ...dummyMealsJson,
      ...dummyMealsHistoryJson,
    ].map(MealLog.fromJson).toList();
    if (parsed.isEmpty) return parsed;

    final anchorUtc = parsed
        .map((m) => m.loggedAt.toUtc())
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final anchorDay =
        DateTime.utc(anchorUtc.year, anchorUtc.month, anchorUtc.day);
    final todayLocal = DateTime(now.year, now.month, now.day);

    // Order today's seeded meals newest-first (Snack -> Lunch -> Breakfast)
    // so increasing past offsets preserve chronological Breakfast -> Lunch -> Snack.
    final todayOriginals = parsed.where((m) {
      final utc = m.loggedAt.toUtc();
      final day = DateTime.utc(utc.year, utc.month, utc.day);
      return anchorDay.difference(day).inDays == 0;
    }).toList()
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));

    final minutesSinceMidnight = now.hour * 60 + now.minute;
    final todayTimestamps = <int, DateTime>{};
    for (var i = 0; i < todayOriginals.length; i++) {
      final desiredAgo = 60 + i * 120; // ~1h, ~3h, ~5h ago
      final int offsetMin;
      if (minutesSinceMidnight == 0) {
        offsetMin = 0;
      } else if (desiredAgo <= minutesSinceMidnight) {
        offsetMin = desiredAgo;
      } else {
        final step = (minutesSinceMidnight / (todayOriginals.length + 1))
            .floor()
            .clamp(1, minutesSinceMidnight);
        offsetMin = (step * (i + 1)).clamp(0, minutesSinceMidnight);
      }
      final candidate = now.subtract(Duration(minutes: offsetMin));
      todayTimestamps[todayOriginals[i].id] = candidate.isBefore(todayLocal)
          ? todayLocal
          : DateTime(
              todayLocal.year,
              todayLocal.month,
              todayLocal.day,
              candidate.hour,
              candidate.minute,
            );
    }

    return parsed.map((meal) {
      final utc = meal.loggedAt.toUtc();
      final mealDay = DateTime.utc(utc.year, utc.month, utc.day);
      final dayDelta = anchorDay.difference(mealDay).inDays;

      if (dayDelta == 0) {
        return meal.copyWith(loggedAt: todayTimestamps[meal.id] ?? now);
      }

      final shiftedDay = todayLocal.subtract(Duration(days: dayDelta));
      return meal.copyWith(
        loggedAt: DateTime(
          shiftedDay.year,
          shiftedDay.month,
          shiftedDay.day,
          utc.hour,
          utc.minute,
          utc.second,
        ),
      );
    }).toList();
  }

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  @override
  Future<List<MealLog>> getTodayMeals() async {
    await _delayAndCheckError();
    final today = (_clock ?? DateTime.now)().toLocal();
    final todayMeals = _store
        .where((meal) => _isSameLocalDay(meal.loggedAt, today))
        .toList()
      ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
    return List<MealLog>.unmodifiable(todayMeals);
  }

  @override
  Future<List<MealLog>> getRecentMeals() async {
    await _delayAndCheckError();
    final sorted = List<MealLog>.of(_store)
      ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
    return List<MealLog>.unmodifiable(sorted);
  }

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
  }) async {
    await _delayAndCheckError();

    final trimmedNotes = notes?.trim();
    final meal = MealLog(
      id: _nextId++,
      userId: 'mock_user_1',
      mealType: mealType.trim(),
      foodName: foodName.trim(),
      carbsG: carbsG,
      calories: calories,
      proteinG: proteinG,
      fatG: fatG,
      loggedAt: (loggedAt ?? (_clock ?? DateTime.now)()).toLocal(),
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
    );

    _store.add(meal);
    return meal;
  }

  @override
  Future<void> deleteMeal(int id) async {
    await _delayAndCheckError();
    _store.removeWhere((meal) => meal.id == id);
  }

  @override
  Future<MealDailySummary> getDailySummary() async {
    await _delayAndCheckError();

    final today = (_clock ?? DateTime.now)().toLocal();
    final todayMeals = _store
        .where((meal) => _isSameLocalDay(meal.loggedAt, today))
        .toList();

    if (todayMeals.isEmpty) {
      return MealDailySummary.empty(
        carbsGoalG: carbsGoalG,
        proteinGoalG: proteinGoalG,
        fatGoalG: fatGoalG,
      );
    }

    var totalCalories = 0;
    var totalCarbsG = 0;
    var totalProteinG = 0;
    var totalFatG = 0;

    for (final meal in todayMeals) {
      totalCalories += meal.calories;
      totalCarbsG += meal.carbsG;
      totalProteinG += meal.proteinG ?? 0;
      totalFatG += meal.fatG ?? 0;
    }

    return MealDailySummary(
      totalCalories: totalCalories,
      totalCarbsG: totalCarbsG,
      totalProteinG: totalProteinG,
      totalFatG: totalFatG,
      carbsGoalG: carbsGoalG,
      proteinGoalG: proteinGoalG,
      fatGoalG: fatGoalG,
      mealsCount: todayMeals.length,
    );
  }
}
