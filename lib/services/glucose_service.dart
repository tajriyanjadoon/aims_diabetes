import '../models/glucose_model.dart';

/// Abstract service contract for blood glucose tracking operations.
///
/// Providers depend on this interface so the app can run offline with
/// `MockGlucoseService` today and swap to a live FastAPI implementation
/// later without changing providers or screens.
abstract class GlucoseService {
  /// Fetches blood glucose readings, ordered newest-first.
  Future<List<GlucoseLog>> getReadings();

  /// Creates and stores a new blood glucose reading.
  Future<GlucoseLog> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
  });

  /// Deletes a blood glucose reading by its [id].
  Future<void> deleteReading(int id);

  /// Computes or fetches aggregated glucose statistics and daily trend points
  /// for the specified number of [days] (default `7`).
  Future<GlucoseSummary> getSummary({int days = 7});
}
