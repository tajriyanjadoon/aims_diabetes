import 'dart:async';

import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/analytics_model.dart';
import 'package:aims_diabetes/providers/analytics_provider.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/notification_provider.dart';
import 'package:aims_diabetes/screens/analytics/analytics_screen.dart';
import 'package:aims_diabetes/screens/dashboard/home_screen.dart';
import 'package:aims_diabetes/screens/notifications/notifications_screen.dart';
import 'package:aims_diabetes/services/analytics_service.dart';
import 'package:aims_diabetes/services/mock_analytics_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_notification_service.dart';
import 'package:aims_diabetes/widgets/common/state_views.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

class _ControllableAnalyticsService implements AnalyticsService {
  _ControllableAnalyticsService(this._delegate);

  final MockAnalyticsService _delegate;
  Completer<void>? gate;
  int calls = 0;

  @override
  Future<AnalyticsSummary> getSummary(AnalyticsPeriod period) async {
    calls++;
    if (gate != null) await gate!.future;
    return _delegate.getSummary(period);
  }
}

void main() {
  DateTime localTodayAt(int hour, int minute) {
    final now = DateTime.now();
    return DateTime(now.year, now.month, now.day, hour, minute);
  }

  final testClockNow = localTodayAt(14, 0);

  AnalyticsProvider createProvider({
    bool emptyData = false,
    bool simulateError = false,
    String simulatedErrorMessage = 'Analytics load failed',
  }) {
    return AnalyticsProvider(
      MockAnalyticsService(
        emptyData: emptyData,
        simulatedDelay: Duration.zero,
        simulateError: simulateError,
        simulatedErrorMessage: simulatedErrorMessage,
        clock: () => testClockNow,
      ),
    );
  }

  Widget wrapWithAnalytics(
    AnalyticsProvider provider,
    Widget child, {
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ChangeNotifierProvider<AnalyticsProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  group('AnalyticsScreen', () {
    testWidgets(
      'renders KPI grid, CustomPainter glucose trend, and proportional TIR bar + legend',
      (tester) async {
        final provider = createProvider();

        await tester.pumpWidget(
          wrapWithAnalytics(provider, const AnalyticsScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Analytics'), findsOneWidget);
        expect(find.text('This month'), findsOneWidget);

        // 2×2 KPI metrics (Figma month values)
        expect(find.byKey(const Key('analytics_metric_grid')), findsOneWidget);
        expect(find.text('118'), findsOneWidget);
        expect(find.text('mg/dL'), findsOneWidget);
        expect(find.text('86'), findsOneWidget);
        expect(find.text('152'), findsOneWidget);
        expect(find.text('22'), findsOneWidget);

        // Glucose trend chart card + CustomPaint + W1..W4 labels
        expect(
          find.byKey(const Key('analytics_glucose_trend_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('analytics_glucose_trend_canvas')),
          findsOneWidget,
        );
        expect(find.text('4 weeks'), findsOneWidget);
        for (final label in ['W1', 'W2', 'W3', 'W4']) {
          expect(find.text(label), findsOneWidget);
        }

        // Proportional TIR bar (flex 8 / 86 / 6) + legend
        final lowFlex = tester.widget<Expanded>(
          find.byKey(const Key('analytics_tir_segment_low')),
        );
        final inRangeFlex = tester.widget<Expanded>(
          find.byKey(const Key('analytics_tir_segment_in_range')),
        );
        final highFlex = tester.widget<Expanded>(
          find.byKey(const Key('analytics_tir_segment_high')),
        );
        expect(lowFlex.flex, 8);
        expect(inRangeFlex.flex, 86);
        expect(highFlex.flex, 6);
        expect(lowFlex.flex + inRangeFlex.flex + highFlex.flex, 100);

        expect(find.text('Low 8%'), findsOneWidget);
        expect(find.text('In range 86%'), findsOneWidget);
        expect(find.text('High 6%'), findsOneWidget);
      },
    );

    testWidgets(
      'period pill opens bottom sheet and selectPeriod updates metrics and chart',
      (tester) async {
        final provider = createProvider();

        await tester.pumpWidget(
          wrapWithAnalytics(provider, const AnalyticsScreen()),
        );
        await tester.pumpAndSettle();

        // Switch to 3 months
        await tester.tap(find.byKey(const Key('analytics_period_pill')));
        await tester.pumpAndSettle();

        expect(find.text('Select period'), findsOneWidget);
        await tester.tap(
          find.byKey(const Key('analytics_period_option_three_months')),
        );
        await tester.pumpAndSettle();

        expect(provider.selectedPeriod, AnalyticsPeriod.threeMonths);
        expect(find.text('121'), findsOneWidget);
        expect(find.text('64'), findsOneWidget);
        expect(find.text('M1'), findsOneWidget);
        expect(find.text('M2'), findsOneWidget);
        expect(find.text('M3'), findsOneWidget);

        // Switch to This week
        await tester.tap(find.byKey(const Key('analytics_period_pill')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('analytics_period_option_week')));
        await tester.pumpAndSettle();

        expect(provider.selectedPeriod, AnalyticsPeriod.week);
        expect(find.text('7 days'), findsOneWidget);
        expect(find.text('148'), findsOneWidget);
        expect(find.text('6'), findsOneWidget);
      },
    );

    testWidgets(
      '"Download report (PDF)" shows honest offline demo SnackBar',
      (tester) async {
        final provider = createProvider();

        await tester.pumpWidget(
          wrapWithAnalytics(provider, const AnalyticsScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('analytics_download_pdf_button')));
        await tester.pumpAndSettle();

        expect(
          find.text("PDF export isn't available in this demo."),
          findsOneWidget,
        );
      },
    );

    testWidgets('shows SkeletonLoader while loading', (tester) async {
      final spy = _ControllableAnalyticsService(
        MockAnalyticsService(
          simulatedDelay: Duration.zero,
          clock: () => testClockNow,
        ),
      );
      spy.gate = Completer<void>();
      final provider = AnalyticsProvider(spy);

      await tester.pumpWidget(
        wrapWithAnalytics(provider, const AnalyticsScreen()),
      );
      await tester.pump();
      await tester.pump();

      expect(find.byType(SkeletonLoader), findsOneWidget);

      spy.gate!.complete();
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('analytics_metric_grid')), findsOneWidget);
    });

    testWidgets('shows ErrorState on failure and EmptyState when empty',
        (tester) async {
      final errorProvider = createProvider(
        simulateError: true,
        simulatedErrorMessage: 'Unable to fetch analytics',
      );
      await tester.pumpWidget(
        wrapWithAnalytics(errorProvider, const AnalyticsScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(ErrorState), findsOneWidget);
      expect(find.text('Unable to fetch analytics'), findsOneWidget);

      final emptyProvider = createProvider(emptyData: true);
      await tester.pumpWidget(
        wrapWithAnalytics(emptyProvider, const AnalyticsScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.text('No analytics data yet'), findsOneWidget);
    });

    testWidgets('pull-to-refresh triggers loadInitial(refresh: true)',
        (tester) async {
      final spy = _ControllableAnalyticsService(
        MockAnalyticsService(
          simulatedDelay: Duration.zero,
          clock: () => testClockNow,
        ),
      );
      final provider = AnalyticsProvider(spy);

      await tester.pumpWidget(
        wrapWithAnalytics(provider, const AnalyticsScreen()),
      );
      await tester.pumpAndSettle();
      expect(spy.calls, 1);

      await tester.fling(
        find.byType(SingleChildScrollView),
        const Offset(0, 300),
        1000,
      );
      await tester.pumpAndSettle();

      expect(spy.calls, 2);
    });

    testWidgets(
      'renders gracefully without AnalyticsProvider (ProviderNotFoundException guard)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const AnalyticsScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Analytics'), findsOneWidget);
        expect(find.text('No analytics data yet'), findsOneWidget);
      },
    );
  });

  group('Analytics entry points', () {
    testWidgets(
      'tapping insight notification ("Weekly insight ready") opens AnalyticsScreen',
      (tester) async {
        final notificationProvider = NotificationProvider(
          MockNotificationService(
            simulatedDelay: Duration.zero,
            clock: () => testClockNow,
          ),
          () => testClockNow,
        );
        final analyticsProvider = createProvider();

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<NotificationProvider>.value(
                value: notificationProvider,
              ),
              ChangeNotifierProvider<AnalyticsProvider>.value(
                value: analyticsProvider,
              ),
            ],
            child: MaterialApp(
              theme: AppTheme.light,
              home: const NotificationsScreen(),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final insightTile = find.byKey(const Key('notification_tile_4'));
        await tester.ensureVisible(insightTile);
        await tester.pumpAndSettle();
        await tester.tap(insightTile);
        await tester.pumpAndSettle();

        expect(find.byType(AnalyticsScreen), findsOneWidget);
        expect(find.text('118'), findsOneWidget);
      },
    );

    testWidgets('Home "Analytics" link opens AnalyticsScreen', (tester) async {
      final authProvider = AuthProvider(MockAuthService());
      await authProvider.initialize();
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      final analyticsProvider = createProvider();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<DashboardProvider>.value(
              value: dashboardProvider,
            ),
            ChangeNotifierProvider<AnalyticsProvider>.value(
              value: analyticsProvider,
            ),
          ],
          child: MaterialApp(
            theme: AppTheme.light,
            home: const Scaffold(body: HomeScreen()),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final analyticsLink = find.byKey(const Key('dashboard_analytics_link'));
      await tester.ensureVisible(analyticsLink);
      await tester.pumpAndSettle();
      await tester.tap(analyticsLink);
      await tester.pumpAndSettle();

      expect(find.byType(AnalyticsScreen), findsOneWidget);
      expect(find.text('Glucose trend'), findsOneWidget);
    });
  });
}
