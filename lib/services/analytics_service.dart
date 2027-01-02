import '../models/analytics_model.dart';

/// Abstract service contract for Analytics & Reports operations.
///
/// Providers depend on this interface so the app runs offline with
/// `MockAnalyticsService` today and can swap to `GET /api/v1/analytics/summary`
/// later without changing providers or screens.
abstract class AnalyticsService {
  /// Fetches aggregated analytics metrics and glucose trend series for [period].
  Future<AnalyticsSummary> getSummary(AnalyticsPeriod period);
}
