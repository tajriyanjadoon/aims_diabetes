/// Immutable data models for the AIMS-Diabetes Water Tracking module.
///
/// Aligned with the verified FastAPI backend contract (Flutter Development Guide
/// Edition 3.0, Chapters 4 & 9: `POST/GET/DELETE /api/v1/health-logs/water`,
/// `GET /api/v1/health-logs/water/daily`) and Figma `09 · Water Intake` /
/// `20 · Add Water`.
///
/// Water tracking records amounts and progress toward a daily goal only — no
/// status classification or medical logic.
library;

/// Parses a server ISO-8601 timestamp string as UTC and converts to local time.
///
/// Per Guide Edition 3.0 (Section 4.6), FastAPI stores timestamps in UTC and
/// may omit the trailing `Z`. If no timezone offset is present, `Z` is appended
/// before parsing so local display times are never shifted.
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

/// A single water intake log entry (in milliliters).
class WaterLog {
  const WaterLog({
    required this.id,
    required this.userId,
    required this.amountMl,
    required this.recordedAt,
  });

  /// Unique record identifier (set by server or mock service).
  final int id;

  /// Owner identifier (set by server from JWT or mock user).
  final String userId;

  /// Amount of water logged in milliliters (e.g. `250`, `500`).
  final int amountMl;

  /// Local timestamp when the water intake was logged.
  final DateTime recordedAt;

  /// Parses a [WaterLog] from backend-shaped JSON.
  factory WaterLog.fromJson(Map<String, dynamic> json) {
    return WaterLog(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      amountMl: _asInt(json['amount_ml']) ?? 0,
      recordedAt: _parseServerTime(json['recorded_at']),
    );
  }

  /// Serializes the fields accepted by `POST /api/v1/health-logs/water`.
  Map<String, dynamic> toJson() => {
        'amount_ml': amountMl,
        'recorded_at': recordedAt.toUtc().toIso8601String(),
      };
}

/// Aggregated daily hydration summary for today.
class WaterDailySummary {
  const WaterDailySummary({
    required this.totalMl,
    this.goalMl = defaultGoalMl,
    required this.logsCount,
  });

  /// Zeroed daily summary returned when no water has been logged today.
  const WaterDailySummary.empty({
    this.goalMl = defaultGoalMl,
  })  : totalMl = 0,
        logsCount = 0;

  /// Default daily hydration goal in milliliters (`2,000 mL` = `2.0 L`).
  static const int defaultGoalMl = 2000;

  /// Total water consumed today in milliliters.
  final int totalMl;

  /// Daily hydration target in milliliters (default `2000`).
  final int goalMl;

  /// Number of water logs recorded today.
  final int logsCount;

  /// Normalized progress ratio clamped to `[0.0, 1.0]`.
  double get progress =>
      goalMl > 0 ? (totalMl / goalMl).clamp(0.0, 1.0) : 0.0;

  /// Percentage of daily goal achieved (e.g. `60.0` for `1200 / 2000 mL`).
  double get percentOfGoal =>
      goalMl > 0 ? (totalMl / goalMl) * 100.0 : 0.0;

  /// Total water consumed today expressed in liters (e.g. `1.2`).
  double get totalLiters => totalMl / 1000.0;

  /// Daily hydration goal expressed in liters (e.g. `2.0`).
  double get goalLiters => goalMl / 1000.0;

  factory WaterDailySummary.fromJson(Map<String, dynamic> json) {
    return WaterDailySummary(
      totalMl: _asInt(json['total_ml']) ?? 0,
      goalMl: _asInt(json['goal_ml']) ?? defaultGoalMl,
      logsCount: _asInt(json['logs_count']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'total_ml': totalMl,
        'goal_ml': goalMl,
        'logs_count': logsCount,
      };
}
