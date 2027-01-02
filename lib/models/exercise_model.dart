/// Immutable data models for the AIMS-Diabetes Exercise Tracking module.
///
/// Aligned with the verified FastAPI backend contract (Flutter Development Guide
/// Edition 3.0, Chapters 4 & 9: `POST/GET/DELETE /api/v1/health-logs/exercise`,
/// `GET /api/v1/health-logs/exercise/weekly-summary`) and Figma
/// `08 · Exercise Tracking` / `19 · Log Workout`.
///
/// Exercise tracking records workout activities, durations, optional calories,
/// and plain intensity labels (`Low`, `Moderate`, `High`) — no medical logic.
library;

/// Parses a server ISO-8601 timestamp string as UTC and converts to local time.
DateTime _parseServerTime(dynamic value) {
  if (value == null) return DateTime.now();
  final raw = value.toString().trim();
  if (raw.isEmpty) return DateTime.now();

  final hasTimezone = raw.endsWith('Z') ||
      raw.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  final normalized = hasTimezone ? raw : '${raw}Z';
  return (DateTime.tryParse(normalized) ?? DateTime.now()).toLocal();
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// A single logged exercise/workout entry.
class ExerciseLog {
  const ExerciseLog({
    required this.id,
    required this.userId,
    required this.activity,
    required this.durationMin,
    this.calories,
    required this.intensity,
    required this.performedAt,
  });

  /// Unique record identifier (set by server or mock service).
  final int id;

  /// Owner identifier (set by server from JWT or mock user).
  final String userId;

  /// Workout activity name (e.g. `Walk`, `Run`, `Cycle`, `Yoga`, `Gym`, `Swim`).
  final String activity;

  /// Active workout duration in minutes.
  final int durationMin;

  /// Optional estimated calories burned (kcal).
  final int? calories;

  /// Plain intensity label (`Low`, `Moderate`, or `High`).
  final String intensity;

  /// Local timestamp when the workout was performed.
  final DateTime performedAt;

  /// Parses an [ExerciseLog] from backend-shaped JSON.
  factory ExerciseLog.fromJson(Map<String, dynamic> json) {
    return ExerciseLog(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      activity: (json['activity'] as String?) ?? 'Walk',
      durationMin: _asInt(json['duration_min']) ?? 0,
      calories: _asInt(json['calories']),
      intensity: (json['intensity'] as String?) ?? 'Moderate',
      performedAt: _parseServerTime(json['performed_at']),
    );
  }

  /// Serializes the fields accepted by `POST /api/v1/health-logs/exercise`.
  Map<String, dynamic> toJson() => {
        'activity': activity,
        'duration_min': durationMin,
        if (calories != null) 'calories': calories,
        'intensity': intensity,
        'performed_at': performedAt.toUtc().toIso8601String(),
      };
}

/// One day's total active minutes for the 7-day "This week" bar chart.
class ExerciseDailyPoint {
  const ExerciseDailyPoint({
    required this.date,
    required this.dayLabel,
    required this.totalMinutes,
    this.isToday = false,
  });

  /// Local calendar date (year, month, day).
  final DateTime date;

  /// Single-letter weekday label (`M`, `T`, `W`, `T`, `F`, `S`, `S`).
  final String dayLabel;

  /// Total active exercise minutes logged on [date] (`0` for rest days).
  final int totalMinutes;

  /// True when [date] represents today's local date (highlighted in brand purple).
  final bool isToday;

  factory ExerciseDailyPoint.fromJson(Map<String, dynamic> json) {
    final parsedDate = _parseServerTime(json['date']);
    return ExerciseDailyPoint(
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      dayLabel: (json['day_label'] as String?) ?? '',
      totalMinutes: _asInt(json['total_minutes']) ?? 0,
      isToday: (json['is_today'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'day_label': dayLabel,
        'total_minutes': totalMinutes,
        'is_today': isToday,
      };
}

/// Aggregated today + 7-day weekly exercise summary.
class ExerciseSummary {
  const ExerciseSummary({
    required this.todayMinutes,
    this.dailyGoalMinutes = defaultDailyGoalMinutes,
    required this.todayCalories,
    required this.todayCount,
    required this.weeklyTotalMinutes,
    this.weeklySeries = const [],
  });

  /// Zeroed summary returned when no exercise logs exist.
  const ExerciseSummary.empty({
    this.dailyGoalMinutes = defaultDailyGoalMinutes,
  })  : todayMinutes = 0,
        todayCalories = 0,
        todayCount = 0,
        weeklyTotalMinutes = 0,
        weeklySeries = const [];

  /// Default daily active-minutes target (`60 min`, matching the Home Exercise tile).
  static const int defaultDailyGoalMinutes = 60;

  /// Total active exercise minutes logged today.
  final int todayMinutes;

  /// Daily active-minutes target (default `60`).
  final int dailyGoalMinutes;

  /// Total calories burned across today's logs (kcal).
  final int todayCalories;

  /// Number of workouts logged today.
  final int todayCount;

  /// Total active minutes across the 7-day weekly window.
  final int weeklyTotalMinutes;

  /// 7 daily totals (oldest → newest) for the "This week" bar chart.
  final List<ExerciseDailyPoint> weeklySeries;

  /// Normalized progress ratio toward today's goal, clamped to `[0.0, 1.0]`.
  double get progress => dailyGoalMinutes > 0
      ? (todayMinutes / dailyGoalMinutes).clamp(0.0, 1.0)
      : 0.0;

  /// True when today's active minutes meet or exceed [dailyGoalMinutes].
  bool get goalMet =>
      dailyGoalMinutes > 0 && todayMinutes >= dailyGoalMinutes;

  factory ExerciseSummary.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['weekly_series'];
    final series = rawSeries is List
        ? rawSeries
            .whereType<Map<String, dynamic>>()
            .map(ExerciseDailyPoint.fromJson)
            .toList(growable: false)
        : const <ExerciseDailyPoint>[];

    return ExerciseSummary(
      todayMinutes: _asInt(json['today_minutes']) ?? 0,
      dailyGoalMinutes:
          _asInt(json['daily_goal_minutes']) ?? defaultDailyGoalMinutes,
      todayCalories: _asInt(json['today_calories']) ?? 0,
      todayCount: _asInt(json['today_count']) ?? 0,
      weeklyTotalMinutes: _asInt(json['weekly_total_minutes']) ?? 0,
      weeklySeries: series,
    );
  }

  Map<String, dynamic> toJson() => {
        'today_minutes': todayMinutes,
        'daily_goal_minutes': dailyGoalMinutes,
        'today_calories': todayCalories,
        'today_count': todayCount,
        'weekly_total_minutes': weeklyTotalMinutes,
        'weekly_series':
            weeklySeries.map((p) => p.toJson()).toList(growable: false),
      };
}
