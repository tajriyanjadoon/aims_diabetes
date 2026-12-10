import 'dart:async';

import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/analytics_model.dart';
import 'package:aims_diabetes/providers/analytics_provider.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/services/analytics_service.dart';
import 'package:aims_diabetes/services/mock_analytics_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _GatedAnalyticsService implements AnalyticsService {
  _GatedAnalyticsService(this._delegate);

  final MockAnalyticsService _delegate;
  Completer<void>? gate;
  int getSummaryCalls = 0;

  @override
  Future<AnalyticsSummary> getSummary(AnalyticsPeriod period) async {
    getSummaryCalls++;
    if (gate != null) await gate!.future;
    return _delegate.getSummary(period);
  }
}

void main() {
  final clockNow = DateTime.now().subtract(const Duration(minutes: 30));

  MockAnalyticsService createService({
    bool emptyData = false,
    bool simulateError = false,
    String simulatedErrorMessage = 'Mock analytics error',
  }) {
    return MockAnalyticsService(
      emptyData: emptyData,
      simulatedDelay: Duration.zero,
      simulateError: simulateError,
      simulatedErrorMessage: simulatedErrorMessage,
      clock: () => clockNow,
    );
  }

  group('AnalyticsProvider', () {
    test(
      'loadInitial loads month summary, toggles isLoading, sets hasLoaded, and guards duplicate concurrent calls',
      () async {
        final spy = _GatedAnalyticsService(createService());
        spy.gate = Completer<void>();

        final provider = AnalyticsProvider(spy);
        final loadingSnapshots = <bool>[];
        provider.addListener(() => loadingSnapshots.add(provider.isLoading));

        expect(provider.selectedPeriod, AnalyticsPeriod.month);
        expect(provider.summary, isNull);
        expect(provider.hasLoaded, isFalse);
        expect(provider.isLoading, isFalse);

        final first = provider.loadInitial();
        final second = provider.loadInitial();

        expect(provider.isLoading, isTrue);
        expect(spy.getSummaryCalls, 1);

        spy.gate!.complete();
        await Future.wait([first, second]);

        expect(provider.isLoading, isFalse);
        expect(provider.hasLoaded, isTrue);
        expect(provider.errorMessage, isNull);
        expect(loadingSnapshots, [true, false]);
        expect(provider.summary, isNotNull);
        expect(provider.summary!.period, AnalyticsPeriod.month);
        expect(provider.summary!.averageGlucose, 118.0);
        expect(provider.summary!.timeInRangePercent, 86);
        expect(provider.summary!.trendSeries, hasLength(4));

        // Redundant call without refresh is skipped.
        await provider.loadInitial();
        expect(spy.getSummaryCalls, 1);
      },
    );

    test('selectPeriod switches between week and threeMonths and loads matching summaries',
        () async {
      final spy = _GatedAnalyticsService(createService());
      final provider = AnalyticsProvider(spy);
      await provider.loadInitial();
      expect(spy.getSummaryCalls, 1);

      await provider.selectPeriod(AnalyticsPeriod.week);
      expect(provider.selectedPeriod, AnalyticsPeriod.week);
      expect(provider.summary?.period, AnalyticsPeriod.week);
      expect(provider.summary?.trendSeries, hasLength(7));
      expect(provider.summary?.activeDays, 6);
      expect(spy.getSummaryCalls, 2);

      await provider.selectPeriod(AnalyticsPeriod.threeMonths);
      expect(provider.selectedPeriod, AnalyticsPeriod.threeMonths);
      expect(provider.summary?.period, AnalyticsPeriod.threeMonths);
      expect(provider.summary?.trendSeries, hasLength(3));
      expect(provider.summary?.averageGlucose, 121.0);
      expect(provider.summary?.activeDays, 64);
      expect(spy.getSummaryCalls, 3);
    });

    test('selectPeriod to the already-selected period is a no-op', () async {
      final spy = _GatedAnalyticsService(createService());
      final provider = AnalyticsProvider(spy);
      await provider.loadInitial();
      expect(spy.getSummaryCalls, 1);

      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.selectPeriod(AnalyticsPeriod.month);

      expect(spy.getSummaryCalls, 1);
      expect(notifications, 0);
    });

    test('error path sets errorMessage cleanly on loadInitial and selectPeriod',
        () async {
      const customError = 'Analytics service unavailable';
      final provider = AnalyticsProvider(
        createService(
          simulateError: true,
          simulatedErrorMessage: customError,
        ),
      );

      await provider.loadInitial();
      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.summary, isNull);
      expect(provider.errorMessage, customError);

      await provider.selectPeriod(AnalyticsPeriod.week);
      expect(provider.selectedPeriod, AnalyticsPeriod.week);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, customError);
    });

    test('clear resets state back to defaults', () async {
      final provider = AnalyticsProvider(createService());
      await provider.loadInitial();
      await provider.selectPeriod(AnalyticsPeriod.threeMonths);
      expect(provider.selectedPeriod, AnalyticsPeriod.threeMonths);
      expect(provider.summary, isNotNull);

      provider.clear();

      expect(provider.selectedPeriod, AnalyticsPeriod.month);
      expect(provider.summary, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
    });
  });

  group('performLogout integration', () {
    testWidgets('clears AnalyticsProvider alongside AuthProvider.logout()',
        (tester) async {
      final authProvider = AuthProvider(MockAuthService());
      await authProvider.initialize();
      final analyticsProvider = AnalyticsProvider(createService());
      await analyticsProvider.loadInitial();
      await analyticsProvider.selectPeriod(AnalyticsPeriod.week);
      expect(analyticsProvider.hasLoaded, isTrue);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<AnalyticsProvider>.value(
              value: analyticsProvider,
            ),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) {
                capturedContext = context;
                return const SizedBox.shrink();
              },
            ),
          ),
        ),
      );

      await performLogout(capturedContext);

      expect(analyticsProvider.selectedPeriod, AnalyticsPeriod.month);
      expect(analyticsProvider.summary, isNull);
      expect(analyticsProvider.hasLoaded, isFalse);
      expect(authProvider.isAuthenticated, isFalse);
    });
  });
}
