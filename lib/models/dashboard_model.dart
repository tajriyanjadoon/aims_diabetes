/// Immutable data models for the AIMS-Diabetes Home Dashboard module.
///
/// Modeled from the Figma Home Dashboard design (`Home Dashboard` / `DARK · Home`)
/// and the AIMS-Diabetes Flutter Development Guide (Edition 3.0, Appendix A).
///
/// NOTE ON BACKEND CONTRACT VERIFICATION:
/// The Development Guide confirms that `GET /api/v1/dashboard` returns an
/// aggregate payload (latest glucose, water, exercise, medications, risk),
/// while individual sub-module keys (`glucose_value`, `measurement_type`,
/// `recorded_at`, `risk_level`, `score`, `max_score`, `status`) follow the
/// verified schemas in Chapter 4.9 / Appendix A.
/// The exact nested envelope structure of `GET /api/v1/dashboard` (including
/// `sparkline_points`, `trend_label`, `reminders`, `updated_label`, and
/// `unread_notifications`) is currently mock/Figma-driven and must be verified
/// against the live FastAPI `/api/v1/dashboard` response before switching
/// `AppConstants.useLiveBackend` to `true`.
library;

/// Parses a server ISO-8601 timestamp string safely as UTC and converts to local time.
///
/// Per Guide Edition 3.0 (Section 4.6), FastAPI stores timestamps in UTC and may
/// omit the trailing `Z`. If no timezone offset is present, `Z` is appended before
/// parsing so local display times are not shifted.
DateTime? _parseServerTime(dynamic value) {
  if (value == null) return null;
  final raw = value.toString().trim();
  if (raw.isEmpty) return null;

  final hasTimezone = raw.endsWith('Z') ||
      raw.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  final normalized = hasTimezone ? raw : '${raw}Z';
  return DateTime.tryParse(normalized)?.toLocal();
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `double`.
double? _asDouble(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toDouble();
  return double.tryParse(value.toString());
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// Top-level aggregate model for the Home Dashboard screen.
class DashboardData {
  const DashboardData({
    this.glucose,
    required this.water,
    required this.exercise,
    required this.medication,
    required this.reminders,
    this.risk,
    this.unreadNotifications = 0,
    this.syncedAt,
  });

  /// Latest blood glucose summary card data (nullable if user has no readings yet).
  final DashboardGlucoseSummary? glucose;

  /// Today's hydration progress summary.
  final DashboardWaterSummary water;

  /// Today's exercise activity progress summary.
  final DashboardExerciseSummary exercise;

  /// Today's medication adherence summary.
  final DashboardMedicationSummary medication;

  /// Upcoming daily reminders shown on the Dashboard.
  ///
  /// Contract status: exact `/api/v1/dashboard` key/shape to verify before live API wiring.
  final List<DashboardReminder> reminders;

  /// Latest CDC prediabetes risk assessment summary (nullable if not taken yet).
  final DashboardRiskSummary? risk;

  /// Count of unread notifications for the header bell badge.
  ///
  /// Contract status: exact `/api/v1/dashboard` key to verify before live API wiring.
  final int unreadNotifications;

  /// Timestamp when this dashboard payload was generated.
  final DateTime? syncedAt;

  factory DashboardData.fromJson(Map<String, dynamic> json) {
    final glucoseMap = json['glucose'];
    final waterMap = json['water'];
    final exerciseMap = json['exercise'];
    final medicationMap = json['medication'];
    final riskMap = json['risk'];
    final remindersRaw = json['reminders'];

    return DashboardData(
      glucose: glucoseMap is Map<String, dynamic>
          ? DashboardGlucoseSummary.fromJson(glucoseMap)
          : null,
      water: waterMap is Map<String, dynamic>
          ? DashboardWaterSummary.fromJson(waterMap)
          : const DashboardWaterSummary(consumedLiters: 0, goalLiters: 2.0),
      exercise: exerciseMap is Map<String, dynamic>
          ? DashboardExerciseSummary.fromJson(exerciseMap)
          : const DashboardExerciseSummary(activeMinutes: 0, goalMinutes: 60),
      medication: medicationMap is Map<String, dynamic>
          ? DashboardMedicationSummary.fromJson(medicationMap)
          : const DashboardMedicationSummary(takenDoses: 0, totalDoses: 0),
      reminders: remindersRaw is List
          ? remindersRaw
              .whereType<Map<String, dynamic>>()
              .map(DashboardReminder.fromJson)
              .toList(growable: false)
          : const [],
      risk: riskMap is Map<String, dynamic>
          ? DashboardRiskSummary.fromJson(riskMap)
          : null,
      unreadNotifications: _asInt(json['unread_notifications']) ?? 0,
      syncedAt: _parseServerTime(json['synced_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        if (glucose != null) 'glucose': glucose!.toJson(),
        'water': water.toJson(),
        'exercise': exercise.toJson(),
        'medication': medication.toJson(),
        'reminders': reminders.map((r) => r.toJson()).toList(growable: false),
        if (risk != null) 'risk': risk!.toJson(),
        'unread_notifications': unreadNotifications,
        if (syncedAt != null) 'synced_at': syncedAt!.toUtc().toIso8601String(),
      };
}

/// Blood glucose hero card summary for the Home Dashboard.
class DashboardGlucoseSummary {
  const DashboardGlucoseSummary({
    required this.glucoseValue,
    this.unit = 'mg/dL',
    required this.measurementType,
    required this.status,
    this.trendLabel,
    this.recordedAt,
    this.sparklinePoints = const [],
  });

  /// Latest glucose value (matches verified `glucose_value` field).
  final double glucoseValue;

  /// Display unit (`mg/dL` or `mmol/L`, derived from user preferences).
  final String unit;

  /// Reading context (matches verified `measurement_type`, e.g. `Fasting`).
  final String measurementType;

  /// Range status label (matches verified `status`, e.g. `In range`, `High`, `Low`).
  final String status;

  /// Short comparison label shown on Figma hero card (e.g. `Stable vs. yesterday`).
  ///
  /// Contract status: mock/Figma field — verify backend key before live API wiring.
  final String? trendLabel;

  /// Timestamp of the reading (matches verified `recorded_at` UTC field).
  final DateTime? recordedAt;

  /// Recent glucose values used to render the hero card sparkline (7 points in Figma).
  ///
  /// Contract status: mock/Figma field — verify whether `/dashboard` or `/health-logs/glucose` supplies these.
  final List<double> sparklinePoints;

  factory DashboardGlucoseSummary.fromJson(Map<String, dynamic> json) {
    final rawPoints = json['sparkline_points'];
    final points = rawPoints is List
        ? rawPoints
            .map(_asDouble)
            .whereType<double>()
            .toList(growable: false)
        : const <double>[];

    return DashboardGlucoseSummary(
      glucoseValue: _asDouble(json['glucose_value']) ?? 0.0,
      unit: (json['unit'] as String?) ?? 'mg/dL',
      measurementType: (json['measurement_type'] as String?) ?? 'Random',
      status: (json['status'] as String?) ?? 'In range',
      trendLabel: json['trend_label'] as String?,
      recordedAt: _parseServerTime(json['recorded_at']),
      sparklinePoints: points,
    );
  }

  Map<String, dynamic> toJson() => {
        'glucose_value': glucoseValue,
        'unit': unit,
        'measurement_type': measurementType,
        'status': status,
        if (trendLabel != null) 'trend_label': trendLabel,
        if (recordedAt != null)
          'recorded_at': recordedAt!.toUtc().toIso8601String(),
        'sparkline_points': sparklinePoints,
      };
}

/// Daily water intake summary card model.
class DashboardWaterSummary {
  const DashboardWaterSummary({
    required this.consumedLiters,
    required this.goalLiters,
  });

  /// Water consumed today in liters (e.g. `1.2`).
  ///
  /// Contract status: `/health-logs/water/daily` uses milliliters (`amount_ml` / `water_goal_ml`);
  /// verify unit conversion when connecting live `GET /api/v1/dashboard`.
  final double consumedLiters;

  /// Daily hydration goal in liters (e.g. `2.0`).
  final double goalLiters;

  /// Normalized progress ratio in `[0.0, 1.0]`.
  double get progress =>
      goalLiters > 0 ? (consumedLiters / goalLiters).clamp(0.0, 1.0) : 0.0;

  factory DashboardWaterSummary.fromJson(Map<String, dynamic> json) {
    return DashboardWaterSummary(
      consumedLiters: _asDouble(json['consumed_liters']) ?? 0.0,
      goalLiters: _asDouble(json['goal_liters']) ?? 2.0,
    );
  }

  Map<String, dynamic> toJson() => {
        'consumed_liters': consumedLiters,
        'goal_liters': goalLiters,
      };
}

/// Daily exercise summary card model.
class DashboardExerciseSummary {
  const DashboardExerciseSummary({
    required this.activeMinutes,
    required this.goalMinutes,
  });

  /// Active exercise minutes logged today (e.g. `42`).
  final int activeMinutes;

  /// Daily exercise target in minutes (e.g. `60`).
  ///
  /// Contract status: verify whether `/dashboard` returns daily or weekly goal minutes.
  final int goalMinutes;

  /// Normalized progress ratio in `[0.0, 1.0]`.
  double get progress =>
      goalMinutes > 0 ? (activeMinutes / goalMinutes).clamp(0.0, 1.0) : 0.0;

  factory DashboardExerciseSummary.fromJson(Map<String, dynamic> json) {
    return DashboardExerciseSummary(
      activeMinutes: _asInt(json['active_minutes']) ?? 0,
      goalMinutes: _asInt(json['goal_minutes']) ?? 60,
    );
  }

  Map<String, dynamic> toJson() => {
        'active_minutes': activeMinutes,
        'goal_minutes': goalMinutes,
      };
}

/// Daily medication adherence summary card model.
class DashboardMedicationSummary {
  const DashboardMedicationSummary({
    required this.takenDoses,
    required this.totalDoses,
  });

  /// Number of scheduled doses taken today (e.g. `1`).
  final int takenDoses;

  /// Total scheduled doses for today (e.g. `2`).
  final int totalDoses;

  /// Normalized progress ratio in `[0.0, 1.0]`.
  double get progress =>
      totalDoses > 0 ? (takenDoses / totalDoses).clamp(0.0, 1.0) : 0.0;

  factory DashboardMedicationSummary.fromJson(Map<String, dynamic> json) {
    return DashboardMedicationSummary(
      takenDoses: _asInt(json['taken_doses']) ?? 0,
      totalDoses: _asInt(json['total_doses']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'taken_doses': takenDoses,
        'total_doses': totalDoses,
      };
}

/// Single reminder row displayed in the Dashboard Reminders card.
class DashboardReminder {
  const DashboardReminder({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.timeLabel,
    required this.category,
    this.isCompleted = false,
  });

  /// Unique identifier for the reminder item.
  final String id;

  /// Primary reminder title (e.g. `Metformin 500 mg`).
  final String title;

  /// Secondary description (e.g. `After breakfast`).
  final String subtitle;

  /// Trailing schedule label (e.g. `1:00 PM`, `Now`, `2:00 PM`).
  final String timeLabel;

  /// Category used for icon and semantic color mapping (`medication`, `water`, `meal`).
  final String category;

  /// Whether the user has completed this reminder.
  final bool isCompleted;

  factory DashboardReminder.fromJson(Map<String, dynamic> json) {
    return DashboardReminder(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      timeLabel: (json['time_label'] as String?) ?? '',
      category: (json['category'] as String?) ?? 'general',
      isCompleted: (json['is_completed'] as bool?) ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'subtitle': subtitle,
        'time_label': timeLabel,
        'category': category,
        'is_completed': isCompleted,
      };
}

/// Prediabetes risk card summary for the Home Dashboard.
class DashboardRiskSummary {
  const DashboardRiskSummary({
    required this.riskLevel,
    this.assessmentName = 'CDC Risk Test',
    this.updatedLabel,
    this.score,
    this.maxScore = 11,
    this.assessedAt,
  });

  /// Risk classification (matches verified `risk_level`, e.g. `Low Risk`).
  final String riskLevel;

  /// Name of the screening instrument shown on the card (`CDC Risk Test`).
  final String assessmentName;

  /// Relative recency label shown in Figma (e.g. `updated 2 weeks ago`).
  ///
  /// Contract status: mock/Figma convenience string — may be derived from `assessed_at` when live.
  final String? updatedLabel;

  /// Numeric CDC score (matches verified `score` field, 0–11).
  final int? score;

  /// Maximum possible CDC score (matches verified `max_score`, default `11`).
  final int maxScore;

  /// Timestamp when the risk assessment was last completed.
  final DateTime? assessedAt;

  factory DashboardRiskSummary.fromJson(Map<String, dynamic> json) {
    return DashboardRiskSummary(
      riskLevel: (json['risk_level'] as String?) ?? 'Unknown',
      assessmentName: (json['assessment_name'] as String?) ?? 'CDC Risk Test',
      updatedLabel: json['updated_label'] as String?,
      score: _asInt(json['score']),
      maxScore: _asInt(json['max_score']) ?? 11,
      assessedAt: _parseServerTime(json['assessed_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'risk_level': riskLevel,
        'assessment_name': assessmentName,
        if (updatedLabel != null) 'updated_label': updatedLabel,
        if (score != null) 'score': score,
        'max_score': maxScore,
        if (assessedAt != null)
          'assessed_at': assessedAt!.toUtc().toIso8601String(),
      };
}
