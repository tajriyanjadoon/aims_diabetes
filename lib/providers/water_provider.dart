import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/water_model.dart';
import '../services/mock_water_service.dart';
import '../services/water_service.dart';

/// State management provider for the Water Tracking module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages loading, saving, error, today's logs, and [WaterDailySummary]
/// state, defaulting to [MockWaterService] for offline development unless a
/// custom [WaterService] is injected.
class WaterProvider extends ChangeNotifier {
  WaterProvider([WaterService? service])
      : _service = service ?? MockWaterService();

  final WaterService _service;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  List<WaterLog> _todayLogs = const [];
  List<WaterLog> _recentLogs = const [];
  WaterDailySummary _summary = const WaterDailySummary.empty();
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while today's water logs and daily summary are being fetched.
  bool get isLoading => _isLoading;

  /// True while a water log is being added or deleted.
  bool get isSaving => _isSaving;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of today's water logs ordered newest-first.
  List<WaterLog> get todayLogs => List<WaterLog>.unmodifiable(_todayLogs);

  /// Unmodifiable list of recent water logs (including prior days) ordered newest-first.
  List<WaterLog> get recentLogs => List<WaterLog>.unmodifiable(_recentLogs);

  /// Aggregated daily hydration summary for today.
  WaterDailySummary get summary => _summary;

  /// True once at least one load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  /// True when no water logs exist for today.
  bool get isEmpty => _todayLogs.isEmpty;

  /// Most recent water log today, or `null` when empty.
  WaterLog? get latestLog => _todayLogs.isEmpty ? null : _todayLogs.first;

  /// Normalized hydration progress toward today's goal (`0.0`–`1.0`).
  double get progress => _summary.progress;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads today's water logs and daily summary together.
  ///
  /// - Ignores duplicate calls while a load is already in progress.
  /// - Skips redundant fetches if already loaded unless [refresh] is `true`.
  Future<void> loadToday({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _todayLogs = await _service.getTodayLogs();
      _recentLogs = await _service.getRecentLogs();
      _summary = await _service.getDailySummary();
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logs a new water intake entry and refreshes today's logs and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> addWater(
    int amountMl, {
    DateTime? recordedAt,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.addWater(
        amountMl: amountMl,
        recordedAt: recordedAt,
      );
      _todayLogs = await _service.getTodayLogs();
      _recentLogs = await _service.getRecentLogs();
      _summary = await _service.getDailySummary();
      _hasLoaded = true;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Deletes a water log by [id] and refreshes today's logs and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteWater(int id) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteWater(id);
      _todayLogs = await _service.getTodayLogs();
      _recentLogs = await _service.getRecentLogs();
      _summary = await _service.getDailySummary();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Resets all cached water state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _isSaving = false;
    _errorMessage = null;
    _todayLogs = const [];
    _recentLogs = const [];
    _summary = const WaterDailySummary.empty();
    _hasLoaded = false;
    notifyListeners();
  }
}
