import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/dashboard_model.dart';
import 'dashboard_service.dart';

/// Live FastAPI implementation of [DashboardService] (read-only aggregate).
///
/// Communicates through the authenticated [ApiClient] against:
/// - `GET /dashboard` (Bearer token and `tz_offset` auto-appended by
///   [ApiClient.get])
///
/// Maps the nested backend aggregate response into the existing
/// [DashboardData] model null-safely (`glucose.latest` and
/// `last_risk_assessment` may both be `null` for new accounts).
class ApiDashboardService implements DashboardService {
  ApiDashboardService(
    this._apiClient, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final ApiClient _apiClient;
  final DateTime Function() _clock;

  @override
  Future<DashboardData> getDashboard() async {
    try {
      final response = await _apiClient.get('/dashboard');

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from dashboard endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      final nowLocal = _clock().toLocal();

      return DashboardData(
        glucose: _mapGlucose(json['glucose']),
        water: _mapWater(json['water']),
        exercise: _mapExercise(json['exercise']),
        medication: _mapMedication(json['medications'] ?? json['medication']),
        reminders: _mapReminders(json['reminders']),
        risk: _mapRisk(
          json['last_risk_assessment'] ?? json['risk'],
          nowLocal: nowLocal,
        ),
        unreadNotifications: _asInt(json['unread_notifications']) ?? 0,
        syncedAt: _parseServerTime(json['synced_at']) ?? nowLocal,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static DashboardGlucoseSummary? _mapGlucose(dynamic raw) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);
    final latestRaw = json['latest'];
    if (latestRaw is! Map) return null;

    final latest = Map<String, dynamic>.from(latestRaw);
    final unit = _nonEmptyString(json['unit']) ??
        _nonEmptyString(latest['unit']) ??
        'mg/dL';
    final value = _asDouble(latest['glucose_value'] ?? latest['value']) ?? 0.0;
    final measurementType =
        _normalizeMeasurementType(latest['measurement_type']?.toString());
    final status = _normalizeGlucoseStatus(
      latest['status']?.toString(),
      value: value,
      targetMin: _asDouble(json['target_min']),
      targetMax: _asDouble(json['target_max']),
    );

    final sparklinePoints = <double>[];
    final rawSparkline = json['sparkline'] ?? json['sparkline_points'];
    if (rawSparkline is List) {
      for (final point in rawSparkline) {
        if (point is num) {
          sparklinePoints.add(point.toDouble());
        } else if (point is Map) {
          final parsed = _asDouble(
            point['avg'] ?? point['average'] ?? point['value'],
          );
          if (parsed != null) sparklinePoints.add(parsed);
        }
      }
    }

    return DashboardGlucoseSummary(
      glucoseValue: value,
      unit: unit,
      measurementType: measurementType,
      status: status,
      trendLabel: _nonEmptyString(json['trend_label']),
      recordedAt: _parseServerTime(latest['recorded_at']),
      sparklinePoints: List<double>.unmodifiable(sparklinePoints),
    );
  }

  static DashboardWaterSummary _mapWater(dynamic raw) {
    if (raw is! Map) {
      return const DashboardWaterSummary(consumedLiters: 0, goalLiters: 2.0);
    }
    final json = Map<String, dynamic>.from(raw);
    final totalMl = _asDouble(json['total_ml']);
    final goalMl = _asDouble(json['goal_ml']);

    final consumedLiters = totalMl != null
        ? totalMl / 1000.0
        : (_asDouble(json['consumed_liters']) ?? 0.0);
    final goalLiters = goalMl != null
        ? goalMl / 1000.0
        : (_asDouble(json['goal_liters']) ?? 2.0);

    return DashboardWaterSummary(
      consumedLiters: consumedLiters,
      goalLiters: goalLiters,
    );
  }

  static DashboardExerciseSummary _mapExercise(dynamic raw) {
    if (raw is! Map) {
      return const DashboardExerciseSummary(activeMinutes: 0, goalMinutes: 60);
    }
    final json = Map<String, dynamic>.from(raw);
    final activeMinutes =
        _asInt(json['today_minutes'] ?? json['active_minutes']) ?? 0;

    final dailyGoal = _asInt(json['goal_minutes']);
    final weeklyGoal = _asInt(json['weekly_goal_minutes']);
    final int goalMinutes;
    if (dailyGoal != null) {
      goalMinutes = dailyGoal;
    } else if (weeklyGoal != null) {
      if (weeklyGoal <= 0) {
        goalMinutes = 0;
      } else {
        final perDay = (weeklyGoal / 7).round();
        goalMinutes = perDay < 1 ? 1 : perDay;
      }
    } else {
      goalMinutes = 60;
    }

    return DashboardExerciseSummary(
      activeMinutes: activeMinutes,
      goalMinutes: goalMinutes,
    );
  }

  static DashboardMedicationSummary _mapMedication(dynamic raw) {
    if (raw is! Map) {
      return const DashboardMedicationSummary(takenDoses: 0, totalDoses: 0);
    }
    final json = Map<String, dynamic>.from(raw);
    return DashboardMedicationSummary(
      takenDoses: _asInt(json['taken_today'] ?? json['taken_doses']) ?? 0,
      totalDoses: _asInt(json['scheduled_today'] ?? json['total_doses']) ?? 0,
    );
  }

  static List<DashboardReminder> _mapReminders(dynamic raw) {
    if (raw is! List) return const <DashboardReminder>[];

    final reminders = <DashboardReminder>[];
    for (var i = 0; i < raw.length; i++) {
      final entry = raw[i];
      if (entry is! Map) continue;
      final json = Map<String, dynamic>.from(entry);
      final category = _nonEmptyString(json['type']) ??
          _nonEmptyString(json['category']) ??
          'general';
      final medId = _asInt(json['medication_id']);
      final id = _nonEmptyString(json['id']) ??
          (medId != null ? 'med_$medId' : '${category}_$i');
      final title = _nonEmptyString(json['title']) ?? '';
      final subtitle = _nonEmptyString(json['subtitle']) ?? '';
      final timeLabel = _formatReminderTime(
        json['time'] ?? json['time_label'],
      );
      final isCompleted = json['is_completed'] == true;

      reminders.add(
        DashboardReminder(
          id: id,
          title: title,
          subtitle: subtitle,
          timeLabel: timeLabel,
          category: category,
          isCompleted: isCompleted,
        ),
      );
    }
    return List<DashboardReminder>.unmodifiable(reminders);
  }

  static DashboardRiskSummary? _mapRisk(
    dynamic raw, {
    required DateTime nowLocal,
  }) {
    if (raw is! Map) return null;
    final json = Map<String, dynamic>.from(raw);

    final rawLevel = _nonEmptyString(json['risk_level']);
    final riskLevel = _normalizeRiskLevel(rawLevel);
    final rawType = _nonEmptyString(json['assessment_type']) ??
        _nonEmptyString(json['assessment_name']);
    final assessmentName =
        (rawType == null || rawType.toUpperCase() == 'CDC_PREDIABETES')
            ? 'CDC Risk Test'
            : rawType;
    final assessedAt = _parseServerTime(json['assessed_at']);
    final updatedLabel = _nonEmptyString(json['updated_label']) ??
        (assessedAt != null
            ? _formatUpdatedLabel(assessedAt, nowLocal)
            : null);

    return DashboardRiskSummary(
      riskLevel: riskLevel,
      assessmentName: assessmentName,
      updatedLabel: updatedLabel,
      score: _asRoundedInt(json['score']),
      maxScore: _asInt(json['max_score']) ?? 11,
      assessedAt: assessedAt,
    );
  }

  static String _normalizeRiskLevel(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return 'Unknown';
    final lower = trimmed.toLowerCase();
    if (lower == 'low' || lower == 'low risk') return 'Low Risk';
    if (lower == 'moderate' || lower == 'medium' || lower == 'moderate risk') {
      return 'Moderate Risk';
    }
    if (lower == 'high' || lower == 'high risk') return 'High Risk';
    return trimmed;
  }

  static String _normalizeMeasurementType(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return 'Random';
    return switch (trimmed.toLowerCase().replaceAll(' ', '_')) {
      'fasting' => 'Fasting',
      'before_meal' || 'pre_meal' => 'Before Meal',
      'after_meal' || 'post_meal' => 'After Meal',
      'bedtime' => 'Bedtime',
      'random' => 'Random',
      _ => trimmed,
    };
  }

  static String _normalizeGlucoseStatus(
    String? raw, {
    required double value,
    double? targetMin,
    double? targetMax,
  }) {
    final normalized = raw?.trim().toLowerCase().replaceAll(' ', '_');
    if (normalized != null && normalized.isNotEmpty) {
      return switch (normalized) {
        'low' || 'very_low' || 'hypoglycemic' => 'Low',
        'high' || 'very_high' || 'hyperglycemic' || 'elevated' => 'High',
        'normal' || 'in_range' || 'in-range' => 'In range',
        _ => raw!.trim(),
      };
    }
    if (targetMin != null && value < targetMin) return 'Low';
    if (targetMax != null && value > targetMax) return 'High';
    return 'In range';
  }

  /// Formats `HH:MM` / `HH:MM:SS` 24-hour reminder times into 12-hour display
  /// labels (e.g. `13:00` → `1:00 PM`) while preserving already-formatted
  /// strings (`"Now"`, `"2:00 PM"`).
  static String _formatReminderTime(dynamic value) {
    final raw = _nonEmptyString(value);
    if (raw == null) return '';
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(raw);
    if (match == null) return raw;
    final hour = int.tryParse(match.group(1)!);
    final minute = int.tryParse(match.group(2)!);
    if (hour == null || minute == null || hour < 0 || hour > 23 || minute > 59) {
      return raw;
    }
    final hour12 = hour % 12 == 0 ? 12 : hour % 12;
    final period = hour >= 12 ? 'PM' : 'AM';
    return '$hour12:${minute.toString().padLeft(2, '0')} $period';
  }

  static String _formatUpdatedLabel(DateTime assessedAt, DateTime now) {
    final diff = now.toLocal().difference(assessedAt.toLocal());
    if (diff.isNegative || diff.inMinutes < 1) return 'updated just now';
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes;
      return mins == 1 ? 'updated 1 min ago' : 'updated $mins mins ago';
    }
    if (diff.inHours < 24) {
      final hours = diff.inHours;
      return hours == 1 ? 'updated 1 hr ago' : 'updated $hours hrs ago';
    }
    final days = diff.inDays;
    if (days == 1) return 'updated yesterday';
    if (days < 7) return 'updated $days days ago';
    if (days < 30) {
      final weeks = days ~/ 7;
      return weeks == 1 ? 'updated 1 week ago' : 'updated $weeks weeks ago';
    }
    final months = days ~/ 30;
    return months == 1 ? 'updated 1 month ago' : 'updated $months months ago';
  }

  static DateTime? _parseServerTime(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final hasTimezone = raw.endsWith('Z') ||
        raw.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
    final normalized = hasTimezone ? raw : '${raw}Z';
    return DateTime.tryParse(normalized)?.toLocal();
  }

  static String? _nonEmptyString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static int? _asRoundedInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw) ?? double.tryParse(raw)?.round();
  }
}
