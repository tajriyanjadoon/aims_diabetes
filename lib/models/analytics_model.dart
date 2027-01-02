/// Immutable data models for the AIMS-Diabetes Analytics & Reports module.
///
/// Aligned with Figma `13 · Analytics & Reports` (`53:256`) and the FastAPI
/// `GET /api/v1/analytics/summary` contract (Flutter Development Guide
/// Edition 3.0, Appendix A).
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

/// Time-range filter for Analytics & Reports.
enum AnalyticsPeriod {
  week,
  month,
  threeMonths;

  /// Display label shown in the App Bar period selector pill.
  String get label => switch (this) {
        AnalyticsPeriod.week => 'This week',
        AnalyticsPeriod.month => 'This month',
        AnalyticsPeriod.threeMonths => '3 months',
      };

  /// Short span label shown in the Glucose trend card header.
  String get spanLabel => switch (this) {
        AnalyticsPeriod.week => '7 days',
        AnalyticsPeriod.month => '4 weeks',
        AnalyticsPeriod.threeMonths => '3 months',
      };

  /// Canonical JSON key.
  String get key => switch (this) {
        AnalyticsPeriod.week => 'week',
        AnalyticsPeriod.month => 'month',
        AnalyticsPeriod.threeMonths => 'three_months',
      };

  /// Parses a JSON period string safely (defaults to [AnalyticsPeriod.month]).
  static AnalyticsPeriod fromJson(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    return switch (normalized) {
      'week' || '7d' || 'this_week' => AnalyticsPeriod.week,
      'three_months' || '3m' || '90d' || 'threeMonths' =>
        AnalyticsPeriod.threeMonths,
      _ => AnalyticsPeriod.month,
    };
  }
}

/// One aggregated bucket point on the Analytics glucose trend chart.
class AnalyticsTrendPoint {
  const AnalyticsTrendPoint({
    required this.label,
    required this.averageGlucose,
    required this.date,
  });

  /// Short x-axis label (e.g. `Mon`, `W1`, `M1`).
  final String label;

  /// Mean blood glucose for this bucket in mg/dL.
  final double averageGlucose;

  /// Anchor local date for this bucket.
  final DateTime date;

  factory AnalyticsTrendPoint.fromJson(Map<String, dynamic> json) {
    return AnalyticsTrendPoint(
      label: (json['label'] as String?) ?? '',
      averageGlucose: _asDouble(json['average_glucose']) ?? 0.0,
      date: _parseServerTime(json['date']),
    );
  }

  Map<String, dynamic> toJson() => {
        'label': label,
        'average_glucose': averageGlucose,
        'date': date.toUtc().toIso8601String(),
      };

  AnalyticsTrendPoint copyWith({
    String? label,
    double? averageGlucose,
    DateTime? date,
  }) {
    return AnalyticsTrendPoint(
      label: label ?? this.label,
      averageGlucose: averageGlucose ?? this.averageGlucose,
      date: date ?? this.date,
    );
  }
}

/// Aggregated analytics metrics and glucose trend series for an [AnalyticsPeriod].
class AnalyticsSummary {
  const AnalyticsSummary({
    required this.period,
    required this.averageGlucose,
    required this.timeInRangePercent,
    required this.lowPercent,
    required this.highPercent,
    required this.avgCarbsPerDay,
    required this.activeDays,
    required this.trendSeries,
    required this.generatedAt,
  });

  /// Zeroed empty summary for a given [period].
  AnalyticsSummary.empty(
    this.period, {
    DateTime? generatedAt,
  })  : averageGlucose = 0.0,
        timeInRangePercent = 0,
        lowPercent = 0,
        highPercent = 0,
        avgCarbsPerDay = 0,
        activeDays = 0,
        trendSeries = const [],
        generatedAt = generatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);

  final AnalyticsPeriod period;

  /// Mean blood glucose across the period in mg/dL.
  final double averageGlucose;

  /// Percentage of readings within the target range (`0–100`).
  final int timeInRangePercent;

  /// Percentage of readings below the target range (`0–100`).
  final int lowPercent;

  /// Percentage of readings above the target range (`0–100`).
  final int highPercent;

  /// Average daily carbohydrate intake in grams.
  final int avgCarbsPerDay;

  /// Number of active/logged days in the period.
  final int activeDays;

  /// Ordered trend buckets (oldest → newest) for the glucose trend chart.
  final List<AnalyticsTrendPoint> trendSeries;

  /// Local timestamp when this summary was generated.
  final DateTime generatedAt;

  /// True when the summary has no recorded trend data or metrics.
  bool get isEmpty => trendSeries.isEmpty && averageGlucose <= 0;

  factory AnalyticsSummary.fromJson(Map<String, dynamic> json) {
    final rawSeries = json['trend_series'];
    final series = rawSeries is List
        ? rawSeries
            .whereType<Map<String, dynamic>>()
            .map(AnalyticsTrendPoint.fromJson)
            .toList(growable: false)
        : const <AnalyticsTrendPoint>[];

    return AnalyticsSummary(
      period: AnalyticsPeriod.fromJson(json['period'] as String?),
      averageGlucose: _asDouble(json['average_glucose']) ?? 0.0,
      timeInRangePercent: _asInt(json['time_in_range_percent']) ?? 0,
      lowPercent: _asInt(json['low_percent']) ?? 0,
      highPercent: _asInt(json['high_percent']) ?? 0,
      avgCarbsPerDay: _asInt(json['avg_carbs_per_day']) ?? 0,
      activeDays: _asInt(json['active_days']) ?? 0,
      trendSeries: series,
      generatedAt: _parseServerTime(json['generated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'period': period.key,
        'average_glucose': averageGlucose,
        'time_in_range_percent': timeInRangePercent,
        'low_percent': lowPercent,
        'high_percent': highPercent,
        'avg_carbs_per_day': avgCarbsPerDay,
        'active_days': activeDays,
        'trend_series':
            trendSeries.map((p) => p.toJson()).toList(growable: false),
        'generated_at': generatedAt.toUtc().toIso8601String(),
      };

  AnalyticsSummary copyWith({
    AnalyticsPeriod? period,
    double? averageGlucose,
    int? timeInRangePercent,
    int? lowPercent,
    int? highPercent,
    int? avgCarbsPerDay,
    int? activeDays,
    List<AnalyticsTrendPoint>? trendSeries,
    DateTime? generatedAt,
  }) {
    return AnalyticsSummary(
      period: period ?? this.period,
      averageGlucose: averageGlucose ?? this.averageGlucose,
      timeInRangePercent: timeInRangePercent ?? this.timeInRangePercent,
      lowPercent: lowPercent ?? this.lowPercent,
      highPercent: highPercent ?? this.highPercent,
      avgCarbsPerDay: avgCarbsPerDay ?? this.avgCarbsPerDay,
      activeDays: activeDays ?? this.activeDays,
      trendSeries: trendSeries ?? this.trendSeries,
      generatedAt: generatedAt ?? this.generatedAt,
    );
  }
}
