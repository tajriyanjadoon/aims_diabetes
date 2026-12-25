import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/dashboard_model.dart';
import '../services/dashboard_service.dart';
import '../services/mock_dashboard_service.dart';

/// State management provider for the Home Dashboard module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages loading, error, and aggregate [DashboardData] state, and defaults
/// to [MockDashboardService] for offline development unless a custom
/// [DashboardService] is injected.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider([DashboardService? service])
      : _service = service ?? MockDashboardService();

  final DashboardService _service;

  bool _isLoading = false;
  String? _errorMessage;
  DashboardData? _data;
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while dashboard data is currently being fetched.
  bool get isLoading => _isLoading;

  /// Latest error message from a failed dashboard fetch, or null.
  String? get errorMessage => _errorMessage;

  /// Current aggregate dashboard data, or null if not yet loaded.
  DashboardData? get data => _data;

  /// True once at least one dashboard load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads the Home Dashboard aggregate data.
  ///
  /// - Ignores duplicate calls while a request is already in progress.
  /// - Skips redundant fetches if data is already loaded unless [refresh] is `true`.
  Future<void> loadDashboard({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _data = await _service.getDashboard();
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Clears all cached dashboard state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _errorMessage = null;
    _data = null;
    _hasLoaded = false;
    notifyListeners();
  }
}
