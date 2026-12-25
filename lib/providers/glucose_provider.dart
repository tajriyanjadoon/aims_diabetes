import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/glucose_model.dart';
import '../services/glucose_service.dart';
import '../services/mock_glucose_service.dart';

/// State management provider for the Glucose Tracking module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages loading, saving, error, readings list, and aggregated [GlucoseSummary]
/// state, defaulting to [MockGlucoseService] for offline development unless a
/// custom [GlucoseService] is injected.
class GlucoseProvider extends ChangeNotifier {
  GlucoseProvider([GlucoseService? service])
      : _service = service ?? MockGlucoseService();

  final GlucoseService _service;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  List<GlucoseLog> _readings = const [];
  GlucoseSummary _summary = const GlucoseSummary.empty();
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while glucose readings and summary are being fetched.
  bool get isLoading => _isLoading;

  /// True while a reading is being added or deleted.
  bool get isSaving => _isSaving;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of glucose readings ordered newest-first.
  List<GlucoseLog> get readings => List<GlucoseLog>.unmodifiable(_readings);

  /// Aggregated statistics and 7-day daily series for the current readings.
  GlucoseSummary get summary => _summary;

  /// True once at least one load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  /// Most recent glucose reading, or `null` when no readings exist.
  GlucoseLog? get latestReading =>
      _readings.isEmpty ? null : _readings.first;

  /// True when there are no stored glucose readings.
  bool get isEmpty => _readings.isEmpty;

  /// Convenience accessor for the 7-day chart daily points (oldest → newest).
  List<GlucoseDailyPoint> get dailySeries => _summary.dailySeries;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads glucose readings and aggregated summary together.
  ///
  /// - Ignores duplicate calls while a load is already in progress.
  /// - Skips redundant fetches if already loaded unless [refresh] is `true`.
  Future<void> loadReadings({
    bool refresh = false,
    int summaryDays = 7,
  }) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _readings = await _service.getReadings();
      _summary = await _service.getSummary(days: summaryDays);
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Adds a new glucose reading and refreshes readings and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
    int summaryDays = 7,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.addReading(
        measurementType: measurementType,
        glucoseValue: glucoseValue,
        notes: notes,
        recordedAt: recordedAt,
      );
      _readings = await _service.getReadings();
      _summary = await _service.getSummary(days: summaryDays);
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

  /// Deletes a glucose reading by [id] and refreshes readings and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteReading(
    int id, {
    int summaryDays = 7,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteReading(id);
      _readings = await _service.getReadings();
      _summary = await _service.getSummary(days: summaryDays);
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Resets all cached glucose state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _isSaving = false;
    _errorMessage = null;
    _readings = const [];
    _summary = const GlucoseSummary.empty();
    _hasLoaded = false;
    notifyListeners();
  }
}
