import '../models/water_model.dart';

/// Abstract service contract for daily water intake tracking.
///
/// Providers depend on this interface so the app can run offline with
/// `MockWaterService` today and swap to a live FastAPI implementation
/// later without changing providers or screens.
abstract class WaterService {
  /// Fetches today's water intake logs, ordered newest-first.
  Future<List<WaterLog>> getTodayLogs();

  /// Fetches recent water intake logs (including prior days), ordered newest-first.
  Future<List<WaterLog>> getRecentLogs();

  /// Logs a new water intake entry in milliliters (defaults [recordedAt] to now).
  Future<WaterLog> addWater({
    required int amountMl,
    DateTime? recordedAt,
  });

  /// Deletes a water intake log by its [id].
  Future<void> deleteWater(int id);

  /// Computes or fetches today's aggregated hydration summary.
  Future<WaterDailySummary> getDailySummary();
}
