/// Immutable data models for the AIMS-Diabetes Glucose Tracking module.
///
/// Aligned with the verified FastAPI backend contract (Flutter Development Guide
/// Edition 3.0, Chapters 4 & 9) and the Figma designs (`06 · Glucose Tracking`
/// and `17 · Add Glucose Reading`).
///
/// Safety note: AIMSD is an educational and self-management tracking tool.
/// Reading status (`Low`, `In range`, `High`) is strictly an informational
/// comparison against the configured target band (default 70–140 mg/dL) and
/// does not perform diagnosis, prediction, or medication guidance.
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

/// Default informational glucose target range (mg/dL), matching Figma `06 · Glucose Tracking`.
abstract final class GlucoseTargetRange {
  static const double defaultMin = 70.0;
  static const double defaultMax = 140.0;

  static const String statusLow = 'Low';
  static const String statusInRange = 'In range';
  static const String statusHigh = 'High';

  /// Classifies a glucose reading strictly against the informational target band.
  static String classify(
    double value, {
    double min = defaultMin,
    double max = defaultMax,
  }) {
    if (value < min) return statusLow;
    if (value > max) return statusHigh;
    return statusInRange;
  }
}

/// A single blood glucose log entry.
class GlucoseLog {
  const GlucoseLog({
    required this.id,
    required this.userId,
    required this.measurementType,
    required this.glucoseValue,
    this.notes,
    required this.status,
    required this.recordedAt,
  });

  /// Unique record identifier (set by server or mock service).
  final int id;

  /// Owner identifier (set by server from JWT or mock user).
  final String userId;

  /// Context of the reading (e.g. `Fasting`, `Before meal`, `After meal`, `Bedtime`).
  final String measurementType;

  /// Blood glucose measurement in mg/dL.
  final double glucoseValue;

  /// Optional user note attached to this reading.
  final String? notes;

  /// Informational range status (`Low`, `In range`, or `High`).
  final String status;

  /// Local timestamp of when the reading was taken.
  final DateTime recordedAt;

  /// Parses a [GlucoseLog] from backend-shaped JSON.
  factory GlucoseLog.fromJson(Map<String, dynamic> json) {
    final value = _asDouble(json['glucose_value']) ?? 0.0;
    final rawStatus = (json['status'] as String?)?.trim();
    final status = (rawStatus != null && rawStatus.isNotEmpty)
        ? rawStatus
        : GlucoseTargetRange.classify(value);

    return GlucoseLog(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      measurementType: (json['measurement_type'] as String?) ?? 'Fasting',
      glucoseValue: value,
      notes: json['notes'] as String?,
      status: status,
      recordedAt: _parseServerTime(json['recorded_at']),
    );
  }

  /// Serializes the fields accepted by `POST /api/v1/health-logs/glucose`.
  Map<String, dynamic> toJson() => {
        'measurement_type': measurementType,
        'glucose_value': glucoseValue,
        if (notes != null && notes!.trim().isNotEmpty) 'notes': notes!.trim(),
        'recorded_at': recordedAt.toUtc().toIso8601String(),
      };
}

/// One day's aggregated point for the 7-day glucose trend chart.
///
/// [averageGlucose] is `null` when no readings were logged on [date], allowing
/// the chart to render gaps safely without crashing.
class GlucoseDailyPoint {
  const GlucoseDailyPoint({
    required this.date,
    required this.dayLabel,
    this.averageGlucose,
    this.readingCount = 0,
  });

  /// Local calendar date (year, month, day).
  final DateTime date;

  /// Short weekday label (e.g. `Mon`, `Tue`, ..., `Sun`).
  final String dayLabel;

  /// Mean glucose value for this day in mg/dL, or `null` if no readings exist.
  final double? averageGlucose;

  /// Number of readings logged on this day.
  final int readingCount;

  bool get hasReadings => readingCount > 0 && averageGlucose != null;

  factory GlucoseDailyPoint.fromJson(Map<String, dynamic> json) {
    final parsedDate = _parseServerTime(json['date']);
    return GlucoseDailyPoint(
      date: DateTime(parsedDate.year, parsedDate.month, parsedDate.day),
      dayLabel: (json['day_label'] as String?) ?? '',
      averageGlucose: _asDouble(json['average_glucose']),
      readingCount: _asInt(json['reading_count']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'date': date.toIso8601String(),
        'day_label': dayLabel,
        'average_glucose': averageGlucose,
        'reading_count': readingCount,
      };
}

/// Aggregated glucose statistics and 7-day daily chart series.
class GlucoseSummary {
  const GlucoseSummary({
    required this.totalReadings,
    required this.averageGlucose,
    required this.timeInRangePercent,
    required this.readingsPerDay,
    this.targetMin = GlucoseTargetRange.defaultMin,
    this.targetMax = GlucoseTargetRange.defaultMax,
    this.lowCount = 0,
    this.inRangeCount = 0,
    this.highCount = 0,
    this.dailySeries = const [],
  });

  /// Zeroed summary returned when no glucose readings exist.
  const GlucoseSummary.empty({
    this.targetMin = GlucoseTargetRange.defaultMin,
    this.targetMax = GlucoseTargetRange.defaultMax,
  })  : totalReadings = 0,
        averageGlucose = 0.0,
        timeInRangePercent = 0.0,
        readingsPerDay = 0.0,
        lowCount = 0,
        inRangeCount = 0,
        highCount = 0,
        dailySeries = const [];

  /// Total number of readings in the summary window.
  final int totalReadings;

  /// Mean glucose value in mg/dL across the summary window.
  final double averageGlucose;

  /// Percentage (`0.0`–`100.0`) of readings within `[targetMin, targetMax]`.
  final double timeInRangePercent;

  /// Average number of readings logged per day over the summary window.
  final double readingsPerDay;

  /// Lower bound of the informational target band (mg/dL).
  final double targetMin;

  /// Upper bound of the informational target band (mg/dL).
  final double targetMax;

  /// Count of readings below [targetMin].
  final int lowCount;

  /// Count of readings within `[targetMin, targetMax]`.
  final int inRangeCount;

  /// Count of readings above [targetMax].
  final int highCount;

  /// Ordered daily points (oldest → newest) for the "Last 7 days" chart.
  final List<GlucoseDailyPoint> dailySeries;

  factory GlucoseSummary.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['daily_series'];
    final series = rawSeries is List
        ? rawSeries
            .whereType<Map<String, dynamic>>()
            .map(GlucoseDailyPoint.fromJson)
            .toList(growable: false)
        : const <GlucoseDailyPoint>[];

    return GlucoseSummary(
      totalReadings: _asInt(json['total_readings']) ?? 0,
      averageGlucose: _asDouble(json['average_glucose']) ?? 0.0,
      timeInRangePercent: _asDouble(json['time_in_range_percent']) ?? 0.0,
      readingsPerDay: _asDouble(json['readings_per_day']) ?? 0.0,
      targetMin: _asDouble(json['target_min']) ?? GlucoseTargetRange.defaultMin,
      targetMax: _asDouble(json['target_max']) ?? GlucoseTargetRange.defaultMax,
      lowCount: _asInt(json['low_count']) ?? 0,
      inRangeCount: _asInt(json['in_range_count']) ?? 0,
      highCount: _asInt(json['high_count']) ?? 0,
      dailySeries: series,
    );
  }

  Map<String, dynamic> toJson() => {
        'total_readings': totalReadings,
        'average_glucose': averageGlucose,
        'time_in_range_percent': timeInRangePercent,
        'readings_per_day': readingsPerDay,
        'target_min': targetMin,
        'target_max': targetMax,
        'low_count': lowCount,
        'in_range_count': inRangeCount,
        'high_count': highCount,
        'daily_series':
            dailySeries.map((p) => p.toJson()).toList(growable: false),
      };
}
