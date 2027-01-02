/// Pre-populated now-relative dummy data for the Analytics & Reports module
/// (Figma `13 · Analytics & Reports`, node `53:256`).
///
/// Generates period summaries for [AnalyticsPeriod.week], [AnalyticsPeriod.month],
/// and [AnalyticsPeriod.threeMonths] with all timestamps computed relative to
/// `now` (never fixed calendar dates, never future-dated).
library;

import '../../models/analytics_model.dart';

const List<String> _weekdayLabels = <String>[
  'Mon',
  'Tue',
  'Wed',
  'Thu',
  'Fri',
  'Sat',
  'Sun',
];

/// Returns a backend-shaped analytics summary map for [period] relative to
/// [now] (defaults to `DateTime.now()`).
Map<String, dynamic> dummyAnalyticsJson(
  AnalyticsPeriod period, {
  DateTime? now,
}) {
  final localNow = (now ?? DateTime.now()).toLocal();
  final todayStart = DateTime(localNow.year, localNow.month, localNow.day);
  final generatedAtIso = localNow.toUtc().toIso8601String();

  switch (period) {
    case AnalyticsPeriod.week:
      const values = <double>[114.0, 120.0, 112.5, 126.0, 120.0, 114.0, 116.5];
      final series = List<Map<String, dynamic>>.generate(7, (i) {
        final dayDate = todayStart.subtract(Duration(days: 6 - i));
        return {
          'label': _weekdayLabels[dayDate.weekday - 1],
          'average_glucose': values[i],
          'date': dayDate.toUtc().toIso8601String(),
        };
      }, growable: false);

      return {
        'period': AnalyticsPeriod.week.key,
        'average_glucose': 118.0,
        'time_in_range_percent': 86,
        'low_percent': 7,
        'high_percent': 7,
        'avg_carbs_per_day': 148,
        'active_days': 6,
        'trend_series': series,
        'generated_at': generatedAtIso,
      };

    case AnalyticsPeriod.month:
      // Matches Figma `13 · Analytics & Reports` (53:256):
      // Avg glucose 118, TIR 86% (Low 8% / High 6%), Avg carbs/day 152g, Active days 22.
      const weekLabels = <String>['W1', 'W2', 'W3', 'W4'];
      const weekValues = <double>[122.0, 119.0, 116.0, 115.0];
      final series = List<Map<String, dynamic>>.generate(4, (i) {
        final anchorDate = todayStart.subtract(Duration(days: (3 - i) * 7));
        return {
          'label': weekLabels[i],
          'average_glucose': weekValues[i],
          'date': anchorDate.toUtc().toIso8601String(),
        };
      }, growable: false);

      return {
        'period': AnalyticsPeriod.month.key,
        'average_glucose': 118.0,
        'time_in_range_percent': 86,
        'low_percent': 8,
        'high_percent': 6,
        'avg_carbs_per_day': 152,
        'active_days': 22,
        'trend_series': series,
        'generated_at': generatedAtIso,
      };

    case AnalyticsPeriod.threeMonths:
      const monthLabels = <String>['M1', 'M2', 'M3'];
      const monthValues = <double>[125.0, 120.0, 118.0];
      final series = List<Map<String, dynamic>>.generate(3, (i) {
        final anchorDate = todayStart.subtract(Duration(days: (2 - i) * 30));
        return {
          'label': monthLabels[i],
          'average_glucose': monthValues[i],
          'date': anchorDate.toUtc().toIso8601String(),
        };
      }, growable: false);

      return {
        'period': AnalyticsPeriod.threeMonths.key,
        'average_glucose': 121.0,
        'time_in_range_percent': 82,
        'low_percent': 9,
        'high_percent': 9,
        'avg_carbs_per_day': 156,
        'active_days': 64,
        'trend_series': series,
        'generated_at': generatedAtIso,
      };
  }
}
