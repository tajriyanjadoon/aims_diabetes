import '../models/exercise_model.dart';

/// Abstract service contract for exercise/workout tracking operations.
///
/// Providers depend on this interface so the app can run offline with
/// `MockExerciseService` today and swap to a live FastAPI implementation
/// later without changing providers or screens.
abstract class ExerciseService {
  /// Fetches today's exercise logs, ordered newest-first.
  Future<List<ExerciseLog>> getTodayLogs();

  /// Fetches recent exercise logs (including prior days), ordered newest-first.
  Future<List<ExerciseLog>> getRecentLogs();

  /// Logs a new workout entry (defaults [performedAt] to now).
  Future<ExerciseLog> addWorkout({
    required String activity,
    required int durationMin,
    int? calories,
    required String intensity,
    DateTime? performedAt,
  });

  /// Deletes a workout log by its [id].
  Future<void> deleteWorkout(int id);

  /// Computes or fetches today's totals and the 7-day weekly bar summary.
  Future<ExerciseSummary> getSummary();
}
