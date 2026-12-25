import 'package:aims_diabetes/core/dummy_data/dummy_analytics.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/analytics_model.dart';
import 'package:aims_diabetes/services/mock_analytics_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final clockNow = DateTime.now().subtract(const Duration(hours: 1));

  group('Analytics models — JSON round-trips, copyWith, and .empty', () {
    test('AnalyticsPeriod exposes label, spanLabel, and key parsing', () {
      expect(AnalyticsPeriod.week.label, 'This week');
      expect(AnalyticsPeriod.week.spanLabel, '7 days');
      expect(AnalyticsPeriod.month.label, 'This month');
      expect(AnalyticsPeriod.month.spanLabel, '4 weeks');
      expect(AnalyticsPeriod.threeMonths.label, '3 months');
      expect(AnalyticsPeriod.threeMonths.spanLabel, '3 months');

      for (final p in AnalyticsPeriod.values) {
        expect(AnalyticsPeriod.fromJson(p.key), p);
      }
    });

    test('AnalyticsTrendPoint and AnalyticsSummary round-trip JSON and support copyWith',
        () {
      final summary = AnalyticsSummary.fromJson(
        dummyAnalyticsJson(AnalyticsPeriod.month, now: clockNow),
      );

      final roundTripped = AnalyticsSummary.fromJson(summary.toJson());
      expect(roundTripped.period, AnalyticsPeriod.month);
      expect(roundTripped.averageGlucose, 118.0);
      expect(roundTripped.timeInRangePercent, 86);
      expect(roundTripped.lowPercent, 8);
      expect(roundTripped.highPercent, 6);
      expect(roundTripped.avgCarbsPerDay, 152);
      expect(roundTripped.activeDays, 22);
      expect(roundTripped.trendSeries, hasLength(4));
      expect(
        roundTripped.generatedAt.toUtc().difference(summary.generatedAt.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      final copiedPoint = summary.trendSeries.first.copyWith(averageGlucose: 130.0);
      expect(copiedPoint.label, 'W1');
      expect(copiedPoint.averageGlucose, 130.0);

      final copiedSummary = summary.copyWith(activeDays: 25);
      expect(copiedSummary.activeDays, 25);
      expect(copiedSummary.averageGlucose, summary.averageGlucose);
    });

    test('AnalyticsSummary.empty initializes zeroed fields and isEmpty == true',
        () {
      final empty = AnalyticsSummary.empty(
        AnalyticsPeriod.week,
        generatedAt: clockNow,
      );

      expect(empty.period, AnalyticsPeriod.week);
      expect(empty.isEmpty, isTrue);
      expect(empty.averageGlucose, 0.0);
      expect(empty.timeInRangePercent, 0);
      expect(empty.lowPercent, 0);
      expect(empty.highPercent, 0);
      expect(empty.avgCarbsPerDay, 0);
      expect(empty.activeDays, 0);
      expect(empty.trendSeries, isEmpty);
    });
  });

  group('MockAnalyticsService', () {
    test('returns expected bucket counts, labels, and 100% TIR sum for every period',
        () async {
      final service = MockAnalyticsService(
        simulatedDelay: Duration.zero,
        clock: () => clockNow,
      );

      final week = await service.getSummary(AnalyticsPeriod.week);
      expect(week.trendSeries, hasLength(7));
      expect(
        week.trendSeries.map((p) => p.label).toSet(),
        {'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'},
      );
      expect(week.lowPercent + week.timeInRangePercent + week.highPercent, 100);

      final month = await service.getSummary(AnalyticsPeriod.month);
      expect(month.trendSeries, hasLength(4));
      expect(
        month.trendSeries.map((p) => p.label).toList(),
        ['W1', 'W2', 'W3', 'W4'],
      );
      expect(month.lowPercent + month.timeInRangePercent + month.highPercent, 100);
      // Matches Figma 13 · Analytics & Reports KPIs
      expect(month.averageGlucose, 118.0);
      expect(month.timeInRangePercent, 86);
      expect(month.lowPercent, 8);
      expect(month.highPercent, 6);
      expect(month.avgCarbsPerDay, 152);
      expect(month.activeDays, 22);

      final threeMonths = await service.getSummary(AnalyticsPeriod.threeMonths);
      expect(threeMonths.trendSeries, hasLength(3));
      expect(
        threeMonths.trendSeries.map((p) => p.label).toList(),
        ['M1', 'M2', 'M3'],
      );
      expect(
        threeMonths.lowPercent +
            threeMonths.timeInRangePercent +
            threeMonths.highPercent,
        100,
      );
    });

    test('generatedAt and bucket dates are relative-to-now (never future or fixed)',
        () async {
      final clockA = DateTime.now().subtract(const Duration(days: 1));
      final clockB = DateTime.now().subtract(const Duration(days: 30));

      final serviceA = MockAnalyticsService(
        simulatedDelay: Duration.zero,
        clock: () => clockA,
      );
      final serviceB = MockAnalyticsService(
        simulatedDelay: Duration.zero,
        clock: () => clockB,
      );

      for (final period in AnalyticsPeriod.values) {
        final summaryA = await serviceA.getSummary(period);
        final summaryB = await serviceB.getSummary(period);

        expect(summaryA.generatedAt.isAfter(clockA), isFalse);
        expect(summaryB.generatedAt.isAfter(clockB), isFalse);
        expect(summaryA.generatedAt, isNot(equals(summaryB.generatedAt)));

        for (final point in summaryA.trendSeries) {
          expect(point.date.isAfter(clockA), isFalse);
        }
        expect(
          summaryA.trendSeries.last.date,
          isNot(equals(summaryB.trendSeries.last.date)),
        );
      }
    });

    test('emptyData returns AnalyticsSummary.empty for requested period',
        () async {
      final service = MockAnalyticsService(
        emptyData: true,
        simulatedDelay: Duration.zero,
        clock: () => clockNow,
      );

      final summary = await service.getSummary(AnalyticsPeriod.month);
      expect(summary.isEmpty, isTrue);
      expect(summary.period, AnalyticsPeriod.month);
      expect(summary.trendSeries, isEmpty);
    });

    test('simulateError throws ApiException with custom message', () async {
      const customMessage = 'Simulated analytics failure';
      final service = MockAnalyticsService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: customMessage,
        clock: () => clockNow,
      );

      await expectLater(
        service.getSummary(AnalyticsPeriod.month),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', customMessage)
              .having((e) => e.statusCode, 'statusCode', 500),
        ),
      );
    });
  });
}
