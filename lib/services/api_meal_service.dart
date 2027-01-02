import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/meal_model.dart';
import 'meal_service.dart';

/// Live FastAPI implementation of [MealService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/health-logs/meals*`:
/// - `GET /health-logs/meals?date=YYYY-MM-DD` (today's meals; `tz_offset`
///   auto-appended by [ApiClient.get]; sorted chronologically to match
///   [MealService.getTodayMeals])
/// - `GET /health-logs/meals?days=N` (multi-day recent meals, newest first;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `POST /health-logs/meals` (body `{ meal_type, name, description,
///   carbs_grams, calories, protein_g?, fat_g?, logged_at? }`)
/// - `DELETE /health-logs/meals/{id}` (`204 No Content`)
/// - `GET /health-logs/meals/daily-totals?date=YYYY-MM-DD` (`totals`,
///   backend-supplied `goals`, and `by_meal_type`)
///
/// `meal_type` values (`Breakfast`, `Lunch`, `Dinner`, `Snack`) are sent 1:1
/// without case conversion so they match backend `by_meal_type` keys. UTC
/// `logged_at` timestamps are converted to local [DateTime]s by
/// [MealLog.fromJson].
class ApiMealService implements MealService {
  ApiMealService(
    this._apiClient, {
    DateTime Function()? clock,
    int recentDays = defaultRecentDays,
  })  : _clock = clock ?? DateTime.now,
        _recentDays = recentDays < 1 ? 1 : recentDays;

  /// Default lookback window (in days) for [getRecentMeals], matching the
  /// 7-day Track screen strip and [MockMealService] history depth.
  static const int defaultRecentDays = 7;

  final ApiClient _apiClient;
  final DateTime Function() _clock;
  final int _recentDays;

  @override
  Future<List<MealLog>> getTodayMeals() async {
    try {
      final today = _formatLocalDate(_clock().toLocal());
      final response = await _apiClient.get(
        '/health-logs/meals',
        queryParameters: <String, dynamic>{'date': today},
      );

      final meals = _parseMealList(response, 'today meals')
        ..sort((a, b) => a.loggedAt.compareTo(b.loggedAt));
      return List<MealLog>.unmodifiable(meals);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<MealLog>> getRecentMeals() async {
    try {
      final response = await _apiClient.get(
        '/health-logs/meals',
        queryParameters: <String, dynamic>{'days': _recentDays},
      );

      final meals = _parseMealList(response, 'recent meals')
        ..sort((a, b) => b.loggedAt.compareTo(a.loggedAt));
      return List<MealLog>.unmodifiable(meals);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<MealLog> addMeal({
    required String mealType,
    required String foodName,
    required int carbsG,
    required int calories,
    int? proteinG,
    int? fatG,
    DateTime? loggedAt,
    String? notes,
  }) async {
    try {
      final trimmedFood = foodName.trim();
      final trimmedNotes = notes?.trim();
      final payload = <String, dynamic>{
        'meal_type': mealType.trim(),
        'name': trimmedFood,
        'description': (trimmedNotes != null && trimmedNotes.isNotEmpty)
            ? trimmedNotes
            : trimmedFood,
        'carbs_grams': carbsG,
        'calories': calories,
        'protein_g': ?proteinG,
        'fat_g': ?fatG,
        if (loggedAt != null) 'logged_at': loggedAt.toUtc().toIso8601String(),
      };

      final response = await _apiClient.post(
        '/health-logs/meals',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from create meal endpoint.',
        );
      }

      return _mapMealLog(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteMeal(int id) async {
    try {
      await _apiClient.delete('/health-logs/meals/$id');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<MealDailySummary> getDailySummary({DateTime? date}) async {
    try {
      final dateParam = _formatLocalDate((date ?? _clock()).toLocal());
      final response = await _apiClient.get(
        '/health-logs/meals/daily-totals',
        queryParameters: <String, dynamic>{'date': dateParam},
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from daily meal totals endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      final totalsRaw = json['totals'];
      final goalsRaw = json['goals'];
      final byMealTypeRaw = json['by_meal_type'];

      var totalCalories = 0;
      var totalCarbsG = 0;
      var totalProteinG = 0;
      var totalFatG = 0;
      var mealsCount = 0;

      if (totalsRaw is Map) {
        final totals = Map<String, dynamic>.from(totalsRaw);
        totalCalories = _asRoundedInt(totals['calories']) ?? 0;
        totalCarbsG =
            _asRoundedInt(totals['carbs_g'] ?? totals['carbs_grams']) ?? 0;
        totalProteinG = _asRoundedInt(totals['protein_g']) ?? 0;
        totalFatG = _asRoundedInt(totals['fat_g']) ?? 0;
        mealsCount =
            _asRoundedInt(totals['meal_count'] ?? totals['meals_count']) ?? 0;
      } else if (byMealTypeRaw is Map) {
        for (final entry in byMealTypeRaw.values) {
          if (entry is! Map) continue;
          final bucket = Map<String, dynamic>.from(entry);
          totalCalories += _asRoundedInt(bucket['calories']) ?? 0;
          totalCarbsG +=
              _asRoundedInt(bucket['carbs_g'] ?? bucket['carbs_grams']) ?? 0;
          totalProteinG += _asRoundedInt(bucket['protein_g']) ?? 0;
          totalFatG += _asRoundedInt(bucket['fat_g']) ?? 0;
          mealsCount +=
              _asRoundedInt(bucket['meal_count'] ?? bucket['meals_count']) ?? 0;
        }
      }

      final goals = goalsRaw is Map
          ? Map<String, dynamic>.from(goalsRaw)
          : const <String, dynamic>{};

      final carbsGoalG = _asRoundedInt(
            goals['carbs_g'] ?? goals['carbs_goal_g'] ?? goals['carbs_grams'],
          ) ??
          MealDailySummary.defaultCarbsGoalG;
      final proteinGoalG =
          _asRoundedInt(goals['protein_g'] ?? goals['protein_goal_g']) ??
              MealDailySummary.defaultProteinGoalG;
      final fatGoalG = _asRoundedInt(goals['fat_g'] ?? goals['fat_goal_g']) ??
          MealDailySummary.defaultFatGoalG;

      return MealDailySummary(
        totalCalories: totalCalories,
        totalCarbsG: totalCarbsG,
        totalProteinG: totalProteinG,
        totalFatG: totalFatG,
        carbsGoalG: carbsGoalG,
        proteinGoalG: proteinGoalG,
        fatGoalG: fatGoalG,
        mealsCount: mealsCount,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static List<MealLog> _parseMealList(dynamic response, String label) {
    if (response is! List) {
      throw ApiException(
        'Unexpected response format from $label endpoint.',
      );
    }

    return response.map((item) {
      if (item is! Map) {
        throw ApiException(
          'Unexpected item format in $label response.',
        );
      }
      return _mapMealLog(item);
    }).toList();
  }

  static MealLog _mapMealLog(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);

    final rawName = _nonEmptyString(json['name']);
    final rawDescription = _nonEmptyString(json['description']);
    final rawFoodName = _nonEmptyString(json['food_name']);
    final resolvedFoodName = rawName ?? rawDescription ?? rawFoodName ?? '';

    final explicitNotes = _nonEmptyString(json['notes']);
    final resolvedNotes = explicitNotes ??
        ((rawDescription != null && rawDescription != resolvedFoodName)
            ? rawDescription
            : null);

    final mealType = _nonEmptyString(json['meal_type']) ?? 'Breakfast';
    final carbsG =
        _asRoundedInt(json['carbs_grams'] ?? json['carbs_g']) ?? 0;
    final calories = _asRoundedInt(json['calories']) ?? 0;
    final proteinG = _asRoundedInt(json['protein_g']);
    final fatG = _asRoundedInt(json['fat_g']);

    return MealLog.fromJson(<String, dynamic>{
      'id': json['id'],
      'user_id': json['user_id'],
      'meal_type': mealType,
      'food_name': resolvedFoodName,
      'carbs_g': carbsG,
      'calories': calories,
      'protein_g': ?proteinG,
      'fat_g': ?fatG,
      'logged_at': json['logged_at'],
      'notes': ?resolvedNotes,
    });
  }

  static String? _nonEmptyString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _formatLocalDate(DateTime localDate) {
    final year = localDate.year.toString().padLeft(4, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final day = localDate.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static int? _asRoundedInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final parsedInt = int.tryParse(raw);
    if (parsedInt != null) return parsedInt;
    final parsedDouble = double.tryParse(raw);
    return parsedDouble?.round();
  }
}
