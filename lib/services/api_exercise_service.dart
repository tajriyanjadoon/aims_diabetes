import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/exercise_model.dart';
import 'exercise_service.dart';

/// Live FastAPI implementation of [ExerciseService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/health-logs/exercise*`:
/// - `GET /health-logs/exercise?date=YYYY-MM-DD` (today's logs, newest first;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `GET /health-logs/exercise?days=N` (multi-day recent logs, newest first;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `POST /health-logs/exercise` (body `{ activity, duration_min, calories?,
///   intensity?, performed_at? }`)
/// - `DELETE /health-logs/exercise/{id}` (`204 No Content`)
/// - `GET /health-logs/exercise/weekly-summary?week=YYYY-MM-DD` (Mon–Sun
///   `total_minutes`, backend `goal_minutes`, nullable `goal_percent`,
///   `active_days`, `sessions`, `calories`, and `by_day[]`)
///
/// Intensity values are mapped bidirectionally between UI display labels
/// (`Low`, `Moderate`, `High`) and the backend's lowercase `Literal` slugs
/// (`low`, `moderate`, `high`). UTC `performed_at` timestamps are converted to
/// local [DateTime]s by [ExerciseLog.fromJson].
class ApiExerciseService implements ExerciseService {
  ApiExerciseService(
    this._apiClient, {
    DateTime Function()? clock,
    int recentDays = defaultRecentDays,
  })  : _clock = clock ?? DateTime.now,
        _recentDays = recentDays < 1 ? 1 : recentDays;

  /// Default lookback window (in days) for [getRecentLogs], matching the
  /// 7-day Track screen strip and [MockExerciseService] history depth.
  static const int defaultRecentDays = 7;

  static const List<String> _singleLetterWeekdays = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  final ApiClient _apiClient;
  final DateTime Function() _clock;
  final int _recentDays;

  /// Maps a UI intensity display label (or valid slug) to the backend's
  /// lowercase slug (`low`, `moderate`, `high`), or `null` if blank/unknown.
  static String? intensityToApi(String? value) {
    final normalized = value?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    return switch (normalized) {
      'low' => 'low',
      'moderate' => 'moderate',
      'high' => 'high',
      _ => null,
    };
  }

  /// Maps a backend lowercase intensity slug (or display label) to the UI
  /// Title Case label (`Low`, `Moderate`, `High`). Falls back to `'Moderate'`
  /// for null/blank input and preserves unknown non-empty values trimmed.
  static String intensityToDisplay(String? value) {
    final trimmed = value?.trim();
    if (trimmed == null || trimmed.isEmpty) return 'Moderate';
    return switch (trimmed.toLowerCase()) {
      'low' => 'Low',
      'moderate' => 'Moderate',
      'high' => 'High',
      _ => trimmed,
    };
  }

  @override
  Future<List<ExerciseLog>> getTodayLogs() async {
    try {
      final today = _formatLocalDate(_clock().toLocal());
      final response = await _apiClient.get(
        '/health-logs/exercise',
        queryParameters: <String, dynamic>{'date': today},
      );

      return _parseLogList(response, 'today exercise logs');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<ExerciseLog>> getRecentLogs() async {
    try {
      final response = await _apiClient.get(
        '/health-logs/exercise',
        queryParameters: <String, dynamic>{'days': _recentDays},
      );

      return _parseLogList(response, 'recent exercise logs');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<ExerciseLog> addWorkout({
    required String activity,
    required int durationMin,
    int? calories,
    required String intensity,
    DateTime? performedAt,
  }) async {
    try {
      final apiIntensity = intensityToApi(intensity);
      final payload = <String, dynamic>{
        'activity': activity.trim(),
        'duration_min': durationMin,
        'calories': ?calories,
        'intensity': ?apiIntensity,
        if (performedAt != null)
          'performed_at': performedAt.toUtc().toIso8601String(),
      };

      final response = await _apiClient.post(
        '/health-logs/exercise',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from create exercise endpoint.',
        );
      }

      return _mapExerciseLog(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteWorkout(int id) async {
    try {
      await _apiClient.delete('/health-logs/exercise/$id');
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<ExerciseSummary> getSummary({DateTime? week}) async {
    try {
      final nowLocal = _clock().toLocal();
      final todayLocal = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
      final weekParam = _formatLocalDate((week ?? nowLocal).toLocal());

      final weeklyRaw = await _apiClient.get(
        '/health-logs/exercise/weekly-summary',
        queryParameters: <String, dynamic>{'week': weekParam},
      );

      if (weeklyRaw is! Map) {
        throw ApiException(
          'Unexpected response format from weekly exercise summary endpoint.',
        );
      }

      final weeklyJson = Map<String, dynamic>.from(weeklyRaw);
      final todayLogs = await getTodayLogs();

      var todayMinutes = 0;
      var todayCalories = 0;
      for (final log in todayLogs) {
        todayMinutes += log.durationMin;
        todayCalories += log.calories ?? 0;
      }

      final weeklyTotalMinutes = _asInt(weeklyJson['total_minutes']) ?? 0;
      final backendWeeklyGoal = _asInt(weeklyJson['goal_minutes']);
      final dailyGoalMinutes = _deriveDailyGoalMinutes(backendWeeklyGoal);

      final byDayRaw = weeklyJson['by_day'];
      final weeklySeries = _parseWeeklySeries(byDayRaw, todayLocal);

      return ExerciseSummary(
        todayMinutes: todayMinutes,
        dailyGoalMinutes: dailyGoalMinutes,
        todayCalories: todayCalories,
        todayCount: todayLogs.length,
        weeklyTotalMinutes: weeklyTotalMinutes,
        weeklySeries: weeklySeries,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Derives a per-day active-minutes target from the backend's weekly
  /// `goal_minutes` preference without hardcoding `150`.
  ///
  /// - `null` (omitted) falls back to [ExerciseSummary.defaultDailyGoalMinutes].
  /// - `<= 0` maps to `0` (safe: [ExerciseSummary.progress] returns `0.0`).
  /// - Positive weekly goals divide evenly across 7 days (minimum `1`).
  static int _deriveDailyGoalMinutes(int? backendWeeklyGoalMinutes) {
    if (backendWeeklyGoalMinutes == null) {
      return ExerciseSummary.defaultDailyGoalMinutes;
    }
    if (backendWeeklyGoalMinutes <= 0) return 0;
    final perDay = (backendWeeklyGoalMinutes / 7).round();
    return perDay < 1 ? 1 : perDay;
  }

  static List<ExerciseDailyPoint> _parseWeeklySeries(
    dynamic rawByDay,
    DateTime todayLocal,
  ) {
    if (rawByDay == null) return const <ExerciseDailyPoint>[];
    if (rawByDay is! List) {
      throw ApiException(
        'Unexpected by_day format in weekly exercise summary response.',
      );
    }

    return List<ExerciseDailyPoint>.unmodifiable(
      rawByDay.map((item) {
        if (item is! Map) {
          throw ApiException(
            'Unexpected item format in weekly exercise summary by_day.',
          );
        }
        final entry = Map<String, dynamic>.from(item);
        final parsedDate = _parseCalendarDate(entry['date']) ?? todayLocal;
        final minutes = _asInt(entry['minutes']) ?? 0;
        return ExerciseDailyPoint(
          date: parsedDate,
          dayLabel: _singleLetterWeekdays[parsedDate.weekday - 1],
          totalMinutes: minutes,
          isToday: parsedDate == todayLocal,
        );
      }),
    );
  }

  static List<ExerciseLog> _parseLogList(dynamic response, String label) {
    if (response is! List) {
      throw ApiException(
        'Unexpected response format from $label endpoint.',
      );
    }

    return List<ExerciseLog>.unmodifiable(
      response.map((item) {
        if (item is! Map) {
          throw ApiException(
            'Unexpected item format in $label response.',
          );
        }
        return _mapExerciseLog(item);
      }),
    );
  }

  static ExerciseLog _mapExerciseLog(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    json['intensity'] = intensityToDisplay(json['intensity']?.toString());
    return ExerciseLog.fromJson(json);
  }

  static String _formatLocalDate(DateTime localDate) {
    final year = localDate.year.toString().padLeft(4, '0');
    final month = localDate.month.toString().padLeft(2, '0');
    final day = localDate.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  /// Parses a `YYYY-MM-DD` local calendar date string without UTC timezone shift.
  static DateTime? _parseCalendarDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (match != null) {
      final year = int.parse(match.group(1)!);
      final month = int.parse(match.group(2)!);
      final day = int.parse(match.group(3)!);
      return DateTime(year, month, day);
    }
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }
}
