import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/exercise_model.dart';
import '../services/exercise_service.dart';
import '../services/mock_exercise_service.dart';

/// State management provider for the Exercise Tracking module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages loading, saving, error, today's workouts, and [ExerciseSummary]
/// (including the 7-day `weeklySeries`) state, defaulting to
/// [MockExerciseService] for offline development unless a custom
/// [ExerciseService] is injected.
class ExerciseProvider extends ChangeNotifier {
  ExerciseProvider([ExerciseService? service])
      : _service = service ?? MockExerciseService();

  final ExerciseService _service;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  List<ExerciseLog> _todayLogs = const [];
  List<ExerciseLog> _recentLogs = const [];
  ExerciseSummary _summary = const ExerciseSummary.empty();
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while today's workouts and summary are being fetched.
  bool get isLoading => _isLoading;

  /// True while a workout is being added or deleted.
  bool get isSaving => _isSaving;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of today's workouts ordered newest-first.
  List<ExerciseLog> get todayLogs => List<ExerciseLog>.unmodifiable(_todayLogs);

  /// Unmodifiable list of recent workouts (including prior days) ordered newest-first.
  List<ExerciseLog> get recentLogs =>
      List<ExerciseLog>.unmodifiable(_recentLogs);

  /// Aggregated today totals and 7-day weekly bar series.
  ExerciseSummary get summary => _summary;

  /// True once at least one load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  /// True when no workouts have been logged today.
  bool get isEmpty => _todayLogs.isEmpty;

  /// Most recent workout logged today, or `null` when empty.
  ExerciseLog? get latestLog => _todayLogs.isEmpty ? null : _todayLogs.first;

  /// Normalized progress toward today's active-minutes goal (`0.0`–`1.0`).
  double get progress => _summary.progress;

  /// True when today's active minutes meet or exceed the daily goal.
  bool get goalMet => _summary.goalMet;

  /// Convenience accessor for the 7-day weekly bar series (oldest → newest).
  List<ExerciseDailyPoint> get weeklySeries => _summary.weeklySeries;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads today's workouts and aggregated summary together.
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
      _summary = await _service.getSummary();
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logs a new workout and refreshes today's logs and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> addWorkout({
    required String activity,
    required int durationMin,
    int? calories,
    required String intensity,
    DateTime? performedAt,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.addWorkout(
        activity: activity,
        durationMin: durationMin,
        calories: calories,
        intensity: intensity,
        performedAt: performedAt,
      );
      _todayLogs = await _service.getTodayLogs();
      _recentLogs = await _service.getRecentLogs();
      _summary = await _service.getSummary();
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

  /// Deletes a workout by [id] and refreshes today's logs and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteWorkout(int id) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteWorkout(id);
      _todayLogs = await _service.getTodayLogs();
      _recentLogs = await _service.getRecentLogs();
      _summary = await _service.getSummary();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Resets all cached exercise state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _isSaving = false;
    _errorMessage = null;
    _todayLogs = const [];
    _recentLogs = const [];
    _summary = const ExerciseSummary.empty();
    _hasLoaded = false;
    notifyListeners();
  }
}
