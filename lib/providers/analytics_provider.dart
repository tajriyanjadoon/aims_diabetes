import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/analytics_model.dart';
import '../services/analytics_service.dart';
import '../services/mock_analytics_service.dart';

/// State management provider for the Analytics & Reports module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages the active [AnalyticsPeriod] (default [AnalyticsPeriod.month]),
/// aggregated [AnalyticsSummary], loading, and error states.
/// Defaults to [MockAnalyticsService] unless a custom [AnalyticsService] is
/// injected.
class AnalyticsProvider extends ChangeNotifier {
  AnalyticsProvider([AnalyticsService? service])
      : _service = service ?? MockAnalyticsService();

  final AnalyticsService _service;

  AnalyticsPeriod _selectedPeriod = AnalyticsPeriod.month;
  AnalyticsSummary? _summary;
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  // ── Public State Getters ──────────────────────────────────────────────────

  /// Currently selected reporting period (default [AnalyticsPeriod.month]).
  AnalyticsPeriod get selectedPeriod => _selectedPeriod;

  /// Latest loaded [AnalyticsSummary] for [selectedPeriod], or `null` if none.
  AnalyticsSummary? get summary => _summary;

  /// True while an analytics summary fetch is in flight.
  bool get isLoading => _isLoading;

  /// True once a summary load has completed successfully at least once.
  bool get hasLoaded => _hasLoaded;

  /// Latest user-facing error message from a failed fetch, or `null`.
  String? get errorMessage => _errorMessage;

  /// True when no summary data is available or the loaded summary is empty.
  bool get isEmpty => _summary == null || _summary!.isEmpty;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads the summary for [selectedPeriod].
  ///
  /// - Guards against duplicate concurrent loads while [isLoading] is `true`.
  /// - Skips redundant fetches once [hasLoaded] is `true` unless [refresh] is `true`.
  Future<void> loadInitial({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    final requestedPeriod = _selectedPeriod;
    try {
      final fetched = await _service.getSummary(requestedPeriod);
      if (requestedPeriod == _selectedPeriod) {
        _summary = fetched;
        _hasLoaded = true;
      }
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Switches to [period] and loads its analytics summary.
  ///
  /// No-op if [period] is already the active [selectedPeriod].
  Future<void> selectPeriod(AnalyticsPeriod period) async {
    if (period == _selectedPeriod) return;

    _selectedPeriod = period;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final fetched = await _service.getSummary(period);
      if (period == _selectedPeriod) {
        _summary = fetched;
        _hasLoaded = true;
      }
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Resets all cached analytics state to defaults (called on logout).
  void clear() {
    _selectedPeriod = AnalyticsPeriod.month;
    _summary = null;
    _isLoading = false;
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }
}
