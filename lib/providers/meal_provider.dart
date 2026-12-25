import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/meal_model.dart';
import '../services/meal_service.dart';
import '../services/mock_meal_service.dart';

/// State management provider for the Meal Tracking module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages today's logged meals ([todayMeals]) and daily nutrition summary
/// ([summary]), defaulting to [MockMealService] for offline development
/// unless a custom [MealService] is injected.
class MealProvider extends ChangeNotifier {
  MealProvider([MealService? service])
      : _service = service ?? MockMealService();

  final MealService _service;

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  List<MealLog> _todayMeals = const [];
  List<MealLog> _recentMeals = const [];
  MealDailySummary _summary = const MealDailySummary.empty();
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while today's meals and daily nutrition summary are being fetched.
  bool get isLoading => _isLoading;

  /// True while a meal is being added or deleted.
  bool get isSaving => _isSaving;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of today's meals ordered chronologically.
  List<MealLog> get todayMeals => List<MealLog>.unmodifiable(_todayMeals);

  /// Unmodifiable list of recent meals across available days, ordered
  /// newest-first.
  List<MealLog> get recentMeals => List<MealLog>.unmodifiable(_recentMeals);

  /// Aggregated today nutrition totals and macro progress.
  MealDailySummary get summary => _summary;

  /// True once at least one load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  /// True when no meals have been logged today.
  bool get isEmpty => _todayMeals.isEmpty;

  /// Total calories logged today (kcal).
  int get totalCalories => _summary.totalCalories;

  /// Total carbohydrates logged today (g).
  int get totalCarbsG => _summary.totalCarbsG;

  /// Total protein logged today (g).
  int get totalProteinG => _summary.totalProteinG;

  /// Total fat logged today (g).
  int get totalFatG => _summary.totalFatG;

  /// Number of meals logged today.
  int get mealsCount => _summary.mealsCount;

  /// Returns `true` when today's logged meals include an entry whose
  /// [MealLog.mealType] matches [type] (case-insensitive).
  bool hasMealType(String type) {
    final target = type.trim().toLowerCase();
    return _todayMeals.any(
      (meal) => meal.mealType.trim().toLowerCase() == target,
    );
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads today's meals and daily nutrition summary together.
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
      _todayMeals = await _service.getTodayMeals();
      _recentMeals = await _service.getRecentMeals();
      _summary = await _service.getDailySummary();
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Logs a new meal and refreshes today's meals and daily summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> addMeal({
    required String mealType,
    required String foodName,
    required int carbsG,
    required int calories,
    int? proteinG,
    int? fatG,
    DateTime? loggedAt,
    String? notes,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.addMeal(
        mealType: mealType,
        foodName: foodName,
        carbsG: carbsG,
        calories: calories,
        proteinG: proteinG,
        fatG: fatG,
        loggedAt: loggedAt,
        notes: notes,
      );
      _todayMeals = await _service.getTodayMeals();
      _recentMeals = await _service.getRecentMeals();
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

  /// Deletes a meal by [id] and refreshes today's meals and daily summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteMeal(int id) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteMeal(id);
      _todayMeals = await _service.getTodayMeals();
      _recentMeals = await _service.getRecentMeals();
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

  /// Resets all cached meal state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _isSaving = false;
    _errorMessage = null;
    _todayMeals = const [];
    _recentMeals = const [];
    _summary = const MealDailySummary.empty();
    _hasLoaded = false;
    notifyListeners();
  }
}
