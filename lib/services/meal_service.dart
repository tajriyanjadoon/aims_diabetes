import '../models/meal_model.dart';

/// Abstract service contract for meal & daily nutrition tracking.
///
/// Providers depend on this interface so the app can run offline with
/// `MockMealService` today and swap to a live FastAPI implementation later
/// without changing providers or screens.
abstract class MealService {
  /// Fetches today's logged meals, ordered chronologically.
  Future<List<MealLog>> getTodayMeals();

  /// Fetches recent logged meals across multiple days, ordered newest-first.
  Future<List<MealLog>> getRecentMeals();

  /// Logs a new meal entry (defaults [loggedAt] to now).
  Future<MealLog> addMeal({
    required String mealType,
    required String foodName,
    required int carbsG,
    required int calories,
    int? proteinG,
    int? fatG,
    DateTime? loggedAt,
    String? notes,
  });

  /// Deletes a logged meal by its [id].
  Future<void> deleteMeal(int id);

  /// Computes or fetches today's nutrition totals and macro progress.
  Future<MealDailySummary> getDailySummary();
}
