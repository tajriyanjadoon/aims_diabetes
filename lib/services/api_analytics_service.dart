import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/analytics_model.dart';
import 'analytics_service.dart';

/// Parsed monthly report envelope returned by `GET /api/v1/analytics/summary`.
///
/// Captures all backend-supplied aggregate metrics (including fields not yet
/// rendered on the compact 2×2 KPI grid, such as `estimated_hba1c`,
/// `previous_month_average`, `trend`, `water`, and nullable
/// `medication_adherence_percent`) alongside the derived [AnalyticsSummary].
class AnalyticsMonthlyReport {
  const AnalyticsMonthlyReport({
    required this.month,
    required this.daysInMonth,
    required this.daysElapsed,
    required this.averageGlucose,
    required this.previousMonthAverage,
    required this.estimatedHba1c,
    required this.timeInRangePercent,
    required this.lowPercent,
    required this.highPercent,
    required this.trend,
    required this.mealsLogged,
    required this.nutritionDaysLogged,
    required this.avgCarbsPerDay,
    required this.avgCaloriesPerDay,
    required this.exerciseSessions,
    required this.exerciseActiveDays,
    required this.exerciseTotalMinutes,
    required this.exerciseTotalCalories,
    required this.waterAvgMlPerDay,
    required this.waterDaysGoalMet,
    required this.waterGoalMl,
    required this.medicationAdherencePercent,
    required this.dailySeries,
    required this.weeklySeries,
  });

  final String month;
  final int daysInMonth;
  final int daysElapsed;
  final double? averageGlucose;
  final double? previousMonthAverage;
  final double? estimatedHba1c;
  final double? timeInRangePercent;
  final int lowPercent;
  final int highPercent;

  /// One of `"improving"`, `"stable"`, `"worsening"`, or `"insufficient_data"`.
  final String trend;

  final int mealsLogged;
  final int nutritionDaysLogged;
  final double? avgCarbsPerDay;
  final double? avgCaloriesPerDay;

  final int exerciseSessions;
  final int exerciseActiveDays;
  final int exerciseTotalMinutes;
  final int exerciseTotalCalories;

  final double? waterAvgMlPerDay;
  final int waterDaysGoalMet;
  final int? waterGoalMl;

  final double? medicationAdherencePercent;

  final List<AnalyticsTrendPoint> dailySeries;
  final List<AnalyticsTrendPoint> weeklySeries;
}

/// Live FastAPI implementation of [AnalyticsService] (read-only monthly summary).
///
/// Communicates through the authenticated [ApiClient] against:
/// - `GET /analytics/summary` (optional `month=YYYY-MM`; Bearer token and
///   `tz_offset` auto-appended by [ApiClient.get])
class ApiAnalyticsService implements AnalyticsService {
  ApiAnalyticsService(
    this._apiClient, {
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  static const List<String> _weekdayLabels = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  static const Set<String> _knownTrends = <String>{
    'improving',
    'stable',
    'worsening',
    'insufficient_data',
  };

  final ApiClient _apiClient;
  final DateTime Function() _clock;

  AnalyticsMonthlyReport? _lastMonthlyReport;

  /// Most recently fetched monthly report metadata (including `trend`,
  /// `previousMonthAverage`, `water`, and nullable `medicationAdherencePercent`).
  AnalyticsMonthlyReport? get lastMonthlyReport => _lastMonthlyReport;

  /// Fetches and parses a single monthly summary from
  /// `GET /analytics/summary` (omitting `month` when null so the backend
  /// defaults to the current month, or passing `month=YYYY-MM`).
  Future<AnalyticsMonthlyReport> getMonthlyReport({String? month}) async {
    try {
      final trimmedMonth = month?.trim();
      final queryParameters = (trimmedMonth != null && trimmedMonth.isNotEmpty)
          ? <String, dynamic>{'month': trimmedMonth}
          : null;

      final response = await _apiClient.get(
        '/analytics/summary',
        queryParameters: queryParameters,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from analytics summary endpoint.',
        );
      }

      final report = _parseMonthlyReport(
        Map<String, dynamic>.from(response),
        fallbackNow: _clock().toLocal(),
      );
      _lastMonthlyReport = report;
      return report;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<AnalyticsSummary> getSummary(
    AnalyticsPeriod period, {
    String? month,
  }) async {
    try {
      final nowLocal = _clock().toLocal();

      if (period == AnalyticsPeriod.threeMonths &&
          (month == null || month.trim().isEmpty)) {
        final months = List<String>.generate(3, (i) {
          final shifted = DateTime(nowLocal.year, nowLocal.month - (2 - i), 1);
          return _formatYearMonth(shifted);
        });
        final reports = <AnalyticsMonthlyReport>[];
        for (final m in months) {
          reports.add(await getMonthlyReport(month: m));
        }
        return _combineThreeMonthReports(reports, generatedAt: nowLocal);
      }

      final report = await getMonthlyReport(month: month);
      return _toAnalyticsSummary(
        report,
        period: period,
        generatedAt: nowLocal,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  static AnalyticsSummary _toAnalyticsSummary(
    AnalyticsMonthlyReport report, {
    required AnalyticsPeriod period,
    required DateTime generatedAt,
  }) {
    final List<AnalyticsTrendPoint> trendSeries;
    if (period == AnalyticsPeriod.week) {
      final daily = report.dailySeries;
      if (daily.isNotEmpty) {
        final tail =
            daily.length > 7 ? daily.sublist(daily.length - 7) : daily;
        trendSeries = List<AnalyticsTrendPoint>.unmodifiable(tail);
      } else {
        trendSeries = report.weeklySeries;
      }
    } else {
      trendSeries = report.weeklySeries.isNotEmpty
          ? report.weeklySeries
          : report.dailySeries;
    }

    final activeDays = report.exerciseActiveDays > 0
        ? report.exerciseActiveDays
        : report.nutritionDaysLogged;

    return AnalyticsSummary(
      period: period,
      averageGlucose: report.averageGlucose ?? 0.0,
      timeInRangePercent: (report.timeInRangePercent ?? 0.0).round().clamp(0, 100),
      lowPercent: report.lowPercent.clamp(0, 100),
      highPercent: report.highPercent.clamp(0, 100),
      avgCarbsPerDay: (report.avgCarbsPerDay ?? 0.0).round(),
      activeDays: activeDays,
      trendSeries: trendSeries,
      generatedAt: generatedAt,
    );
  }

  static AnalyticsSummary _combineThreeMonthReports(
    List<AnalyticsMonthlyReport> reports, {
    required DateTime generatedAt,
  }) {
    final glucoseValues = <double>[];
    final tirValues = <double>[];
    final lowValues = <int>[];
    final highValues = <int>[];
    final carbsValues = <double>[];
    var totalActiveDays = 0;
    final trendPoints = <AnalyticsTrendPoint>[];

    for (var i = 0; i < reports.length; i++) {
      final report = reports[i];
      if (report.averageGlucose != null && report.averageGlucose! > 0) {
        glucoseValues.add(report.averageGlucose!);
        final anchor = _parseYearMonth(report.month) ??
            DateTime(generatedAt.year, generatedAt.month - (2 - i), 1);
        trendPoints.add(
          AnalyticsTrendPoint(
            label: 'M${i + 1}',
            averageGlucose: report.averageGlucose!,
            date: anchor,
          ),
        );
      }
      if (report.timeInRangePercent != null) {
        tirValues.add(report.timeInRangePercent!);
        lowValues.add(report.lowPercent);
        highValues.add(report.highPercent);
      }
      if (report.avgCarbsPerDay != null && report.avgCarbsPerDay! > 0) {
        carbsValues.add(report.avgCarbsPerDay!);
      }
      totalActiveDays += report.exerciseActiveDays > 0
          ? report.exerciseActiveDays
          : report.nutritionDaysLogged;
    }

    double avgOf(List<double> list) => list.isEmpty
        ? 0.0
        : list.reduce((a, b) => a + b) / list.length;
    int avgIntOf(List<int> list) => list.isEmpty
        ? 0
        : (list.reduce((a, b) => a + b) / list.length).round();

    return AnalyticsSummary(
      period: AnalyticsPeriod.threeMonths,
      averageGlucose: avgOf(glucoseValues),
      timeInRangePercent: avgOf(tirValues).round().clamp(0, 100),
      lowPercent: avgIntOf(lowValues).clamp(0, 100),
      highPercent: avgIntOf(highValues).clamp(0, 100),
      avgCarbsPerDay: avgOf(carbsValues).round(),
      activeDays: totalActiveDays,
      trendSeries: List<AnalyticsTrendPoint>.unmodifiable(trendPoints),
      generatedAt: generatedAt,
    );
  }

  static AnalyticsMonthlyReport _parseMonthlyReport(
    Map<String, dynamic> json, {
    required DateTime fallbackNow,
  }) {
    final month = _nonEmptyString(json['month']) ?? _formatYearMonth(fallbackNow);
    final monthAnchor = _parseYearMonth(month) ??
        DateTime(fallbackNow.year, fallbackNow.month, 1);

    final glucose = json['glucose'] is Map
        ? Map<String, dynamic>.from(json['glucose'] as Map)
        : const <String, dynamic>{};
    final nutrition = json['nutrition'] is Map
        ? Map<String, dynamic>.from(json['nutrition'] as Map)
        : const <String, dynamic>{};
    final exercise = json['exercise'] is Map
        ? Map<String, dynamic>.from(json['exercise'] as Map)
        : const <String, dynamic>{};
    final water = json['water'] is Map
        ? Map<String, dynamic>.from(json['water'] as Map)
        : const <String, dynamic>{};

    final averageGlucose =
        _asDouble(glucose['average'] ?? glucose['average_glucose']);
    final tirPercent = _asDouble(glucose['time_in_range_percent']);

    // Compute Low / High percentages from explicit fields or hypo/hyper counts.
    final explicitLow =
        _asDouble(glucose['low_percent'] ?? glucose['below_range_percent']);
    final explicitHigh =
        _asDouble(glucose['high_percent'] ?? glucose['above_range_percent']);
    final hypoCount = _asInt(
      glucose['hypo_count'] ??
          glucose['low_count'] ??
          glucose['below_range_count'] ??
          glucose['hypoglycemic_count'],
    );
    final hyperCount = _asInt(
      glucose['hyper_count'] ??
          glucose['high_count'] ??
          glucose['above_range_count'] ??
          glucose['hyperglycemic_count'],
    );
    final inRangeCount = _asInt(glucose['in_range_count']);
    final totalCount = _asInt(
          glucose['reading_count'] ??
              glucose['total_readings'] ??
              glucose['count'],
        ) ??
        ((hypoCount ?? 0) + (hyperCount ?? 0) + (inRangeCount ?? 0));

    final int lowPercent;
    if (explicitLow != null) {
      lowPercent = explicitLow.round().clamp(0, 100);
    } else if (hypoCount != null && totalCount > 0) {
      lowPercent = ((hypoCount / totalCount) * 100).round().clamp(0, 100);
    } else {
      lowPercent = 0;
    }

    final int highPercent;
    if (explicitHigh != null) {
      highPercent = explicitHigh.round().clamp(0, 100);
    } else if (hyperCount != null && totalCount > 0) {
      highPercent = ((hyperCount / totalCount) * 100).round().clamp(0, 100);
    } else {
      highPercent = 0;
    }

    final rawTrend = _nonEmptyString(glucose['trend'])?.toLowerCase();
    final trend = (rawTrend != null && _knownTrends.contains(rawTrend))
        ? rawTrend
        : 'insufficient_data';

    final dailySeries = _parseDailySeries(glucose['daily'], monthAnchor);
    final weeklySeries = _parseWeeklySeries(glucose['weekly'], monthAnchor);

    return AnalyticsMonthlyReport(
      month: month,
      daysInMonth: _asInt(json['days_in_month']) ?? 30,
      daysElapsed: _asInt(json['days_elapsed']) ?? 0,
      averageGlucose: averageGlucose,
      previousMonthAverage: _asDouble(glucose['previous_month_average']),
      estimatedHba1c: _asDouble(glucose['estimated_hba1c']),
      timeInRangePercent: tirPercent,
      lowPercent: lowPercent,
      highPercent: highPercent,
      trend: trend,
      mealsLogged: _asInt(nutrition['meals_logged']) ?? 0,
      nutritionDaysLogged: _asInt(nutrition['days_logged']) ?? 0,
      avgCarbsPerDay: _asDouble(nutrition['avg_carbs_per_day']),
      avgCaloriesPerDay: _asDouble(nutrition['avg_calories_per_day']),
      exerciseSessions: _asInt(exercise['sessions']) ?? 0,
      exerciseActiveDays: _asInt(exercise['active_days']) ?? 0,
      exerciseTotalMinutes: _asInt(exercise['total_minutes']) ?? 0,
      exerciseTotalCalories: _asInt(exercise['total_calories']) ?? 0,
      waterAvgMlPerDay: _asDouble(water['avg_ml_per_day']),
      waterDaysGoalMet: _asInt(water['days_goal_met']) ?? 0,
      waterGoalMl: _asInt(water['goal_ml']),
      medicationAdherencePercent:
          _asDouble(json['medication_adherence_percent']),
      dailySeries: dailySeries,
      weeklySeries: weeklySeries,
    );
  }

  static List<AnalyticsTrendPoint> _parseDailySeries(
    dynamic rawDaily,
    DateTime monthAnchor,
  ) {
    if (rawDaily is! List) return const <AnalyticsTrendPoint>[];

    final points = <AnalyticsTrendPoint>[];
    for (var i = 0; i < rawDaily.length; i++) {
      final entry = rawDaily[i];
      if (entry is num) {
        final date = DateTime(monthAnchor.year, monthAnchor.month, i + 1);
        points.add(
          AnalyticsTrendPoint(
            label: _weekdayLabels[date.weekday - 1],
            averageGlucose: entry.toDouble(),
            date: date,
          ),
        );
      } else if (entry is Map) {
        final map = Map<String, dynamic>.from(entry);
        final avg = _asDouble(
          map['average'] ?? map['avg'] ?? map['average_glucose'] ?? map['value'],
        );
        if (avg == null) continue;
        final date = _parseCalendarDate(map['date']) ??
            DateTime(monthAnchor.year, monthAnchor.month, i + 1);
        points.add(
          AnalyticsTrendPoint(
            label: _weekdayLabels[date.weekday - 1],
            averageGlucose: avg,
            date: date,
          ),
        );
      }
    }
    return List<AnalyticsTrendPoint>.unmodifiable(points);
  }

  static List<AnalyticsTrendPoint> _parseWeeklySeries(
    dynamic rawWeekly,
    DateTime monthAnchor,
  ) {
    if (rawWeekly is! List) return const <AnalyticsTrendPoint>[];

    final points = <AnalyticsTrendPoint>[];
    for (var i = 0; i < rawWeekly.length; i++) {
      final entry = rawWeekly[i];
      if (entry is! Map) continue;
      final map = Map<String, dynamic>.from(entry);
      final avg = _asDouble(map['average'] ?? map['average_glucose']);
      if (avg == null) continue;
      final weekDate = _parseCalendarDate(map['week_start']) ??
          monthAnchor.add(Duration(days: i * 7));
      points.add(
        AnalyticsTrendPoint(
          label: 'W${points.length + 1}',
          averageGlucose: avg,
          date: weekDate,
        ),
      );
    }
    return List<AnalyticsTrendPoint>.unmodifiable(points);
  }

  static String _formatYearMonth(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    return '$year-$month';
  }

  static DateTime? _parseYearMonth(String? value) {
    if (value == null) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})').firstMatch(value.trim());
    if (match == null) return null;
    final year = int.tryParse(match.group(1)!);
    final month = int.tryParse(match.group(2)!);
    if (year == null || month == null || month < 1 || month > 12) return null;
    return DateTime(year, month, 1);
  }

  static DateTime? _parseCalendarDate(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw);
    if (match != null) {
      return DateTime(
        int.parse(match.group(1)!),
        int.parse(match.group(2)!),
        int.parse(match.group(3)!),
      );
    }
    final parsed = DateTime.tryParse(raw)?.toLocal();
    if (parsed == null) return null;
    return DateTime(parsed.year, parsed.month, parsed.day);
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
}
