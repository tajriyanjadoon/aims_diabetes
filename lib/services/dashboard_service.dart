import '../models/dashboard_model.dart';

/// Abstract service contract for fetching Home Dashboard aggregate data.
///
/// Providers depend on this interface so the app can run on
/// `MockDashboardService` during offline development and swap to a live
/// FastAPI implementation later without modifying providers or screens.
abstract class DashboardService {
  /// Fetches the aggregate Home Dashboard data for the current user.
  Future<DashboardData> getDashboard();
}
