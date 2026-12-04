import '../core/dummy_data/dummy_dashboard.dart';
import '../core/network/api_exception.dart';
import '../models/dashboard_model.dart';
import 'dashboard_service.dart';

/// Mock implementation of [DashboardService] for offline development and testing.
///
/// - Makes zero HTTP requests and never imports or invokes `ApiClient`.
/// - Parses [dummyDashboardJson] via [DashboardData.fromJson] so the model
///   deserialization path is exercised identically to a live backend response.
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   testing loading skeletons and error states.
class MockDashboardService implements DashboardService {
  MockDashboardService({
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load dashboard data. Please try again.',
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, [getDashboard] throws an [ApiException] instead of returning data.
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function() _clock;

  @override
  Future<DashboardData> getDashboard() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }

    return DashboardData.fromJson(dummyDashboardJson(now: _clock()));
  }
}
