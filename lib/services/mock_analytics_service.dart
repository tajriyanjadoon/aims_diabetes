import '../core/dummy_data/dummy_analytics.dart';
import '../core/network/api_exception.dart';
import '../models/analytics_model.dart';
import 'analytics_service.dart';

/// Offline in-memory implementation of [AnalyticsService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Generates now-relative summaries via [dummyAnalyticsJson] using [clock]
///   (default `DateTime.now`), never fixed calendar dates.
/// - Supports [emptyData], [simulatedDelay], and [simulateError] flags for
///   exercising empty, loading, and error states.
class MockAnalyticsService implements AnalyticsService {
  MockAnalyticsService({
    this.emptyData = false,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load analytics summary. Please try again.',
    DateTime Function()? clock,
  }) : _clock = clock;

  /// When `true`, [getSummary] returns [AnalyticsSummary.empty] for any period.
  final bool emptyData;

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, [getSummary] throws an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;

  DateTime _now() => (_clock ?? DateTime.now)().toLocal();

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  @override
  Future<AnalyticsSummary> getSummary(AnalyticsPeriod period) async {
    await _delayAndCheckError();

    final now = _now();
    if (emptyData) {
      return AnalyticsSummary.empty(period, generatedAt: now);
    }

    return AnalyticsSummary.fromJson(dummyAnalyticsJson(period, now: now));
  }
}
