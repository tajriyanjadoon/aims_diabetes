import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/water/add_water_screen.dart';
import 'package:aims_diabetes/screens/water/water_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapWithWaterProvider(
  WaterProvider provider,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<WaterProvider>.value(
    value: provider,
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: child,
    ),
  );
}

void main() {
  group('WaterScreen widget tests', () {
    testWidgets(
      'populated state renders hero progress card (1.2 / 2.0 L, 60%, droplets), quick-add row, and today logs',
      (tester) async {
        final service = MockWaterService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 14, 0),
        );
        final provider = WaterProvider(service);

        await tester.pumpWidget(
          _wrapWithWaterProvider(provider, const WaterScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Water Intake'), findsOneWidget);
        expect(find.byKey(const Key('water_today_pill')), findsOneWidget);

        // Hero progress card
        expect(find.byKey(const Key('water_progress_card')), findsOneWidget);
        expect(find.text('1.2'), findsOneWidget);
        expect(find.text('/ 2.0 L'), findsOneWidget);
        expect(find.text('60% of your daily goal · 1,200 mL'), findsOneWidget);
        expect(find.byKey(const Key('water_droplets_row')), findsOneWidget);

        // Quick-add row
        expect(find.byKey(const Key('water_quick_add_row')), findsOneWidget);
        expect(find.byKey(const Key('water_quick_add_250')), findsOneWidget);
        expect(find.byKey(const Key('water_quick_add_500')), findsOneWidget);
        expect(find.byKey(const Key('water_quick_add_custom')), findsOneWidget);

        // Today's intake list + sticky button
        expect(find.text("Today's intake"), findsOneWidget);
        expect(find.text('4 logs'), findsOneWidget);
        expect(find.byKey(const Key('water_today_logs_card')), findsOneWidget);
        expect(find.byKey(const Key('water_add_button')), findsOneWidget);
      },
    );

    testWidgets(
      'empty state renders EmptyState with "+ Add water" CTA',
      (tester) async {
        final service = MockWaterService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = WaterProvider(service);

        await tester.pumpWidget(
          _wrapWithWaterProvider(provider, const WaterScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('No water logged yet'), findsOneWidget);
        expect(find.text('+ Add water'), findsOneWidget);
        expect(find.byKey(const Key('water_add_button')), findsNothing);
      },
    );

    testWidgets(
      'quick-add +250 mL logs immediately and updates total, percent, and log count',
      (tester) async {
        final service = MockWaterService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 14, 0),
        );
        final provider = WaterProvider(service);

        await tester.pumpWidget(
          _wrapWithWaterProvider(provider, const WaterScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('water_quick_add_250')));
        await tester.pumpAndSettle();

        expect(find.text('+250 mL logged'), findsOneWidget);
        expect(provider.summary.totalMl, 1450);
        expect(provider.summary.logsCount, 5);
        expect(find.text('5 logs'), findsOneWidget);
        expect(find.text('73% of your daily goal · 1,450 mL'), findsOneWidget);
      },
    );
  });

  group('AddWaterScreen validation & save flow', () {
    testWidgets(
      'rejects empty and out-of-range amounts without adding to provider',
      (tester) async {
        final service = MockWaterService(
          initialLogs: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = WaterProvider(service);

        await tester.pumpWidget(
          _wrapWithWaterProvider(
            provider,
            const AddWaterScreen(initialCustomMode: true),
          ),
        );

        // 1) Empty amount
        await tester.tap(find.byKey(const Key('add_water_save_button')));
        await tester.pump();
        expect(find.text('Enter a water amount'), findsOneWidget);
        expect(provider.todayLogs, isEmpty);

        // 2) Below minimum (< 1 mL)
        await tester.enterText(
          find.byKey(const Key('add_water_amount_field')),
          '0',
        );
        await tester.tap(find.byKey(const Key('add_water_save_button')));
        await tester.pump();
        expect(
          find.text('Amount must be between 1 and 3000 mL'),
          findsOneWidget,
        );
        expect(provider.todayLogs, isEmpty);

        // 3) Above maximum (> 3000 mL)
        await tester.enterText(
          find.byKey(const Key('add_water_amount_field')),
          '3500',
        );
        await tester.tap(find.byKey(const Key('add_water_save_button')));
        await tester.pump();
        expect(
          find.text('Amount must be between 1 and 3000 mL'),
          findsOneWidget,
        );
        expect(provider.todayLogs, isEmpty);
      },
    );

    testWidgets(
      'valid save from WaterScreen adds log, pops back, and updates total & percent',
      (tester) async {
        final service = MockWaterService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 14, 0),
        );
        final provider = WaterProvider(service);

        await tester.pumpWidget(
          _wrapWithWaterProvider(provider, const WaterScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('water_add_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AddWaterScreen), findsOneWidget);

        // Select 500 mL preset chip and save
        await tester.tap(find.byKey(const Key('add_water_chip_500')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('add_water_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Water added'), findsOneWidget);
        expect(find.byType(WaterScreen), findsOneWidget);
        expect(provider.summary.totalMl, 1700);
        expect(provider.summary.logsCount, 5);
        expect(find.text('85% of your daily goal · 1,700 mL'), findsOneWidget);
      },
    );
  });

  group('Dashboard & MainShell water integration', () {
    Widget buildShellApp(WaterProvider waterProvider) {
      final authProvider = AuthProvider(MockAuthService());
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider,
          ),
          ChangeNotifierProvider<GlucoseProvider>.value(value: glucoseProvider),
          ChangeNotifierProvider<WaterProvider>.value(value: waterProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const MainShell(),
        ),
      );
    }

    testWidgets(
      'Home Water tile reflects WaterProvider and opens WaterScreen on tap',
      (tester) async {
        final waterProvider = WaterProvider(
          MockWaterService(
            simulatedDelay: Duration.zero,
            clock: () => DateTime(2026, 11, 30, 14, 0),
          ),
        );

        await tester.pumpWidget(buildShellApp(waterProvider));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('dashboard_water_tile')), findsOneWidget);
        expect(find.text('1.2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('dashboard_water_tile')));
        await tester.pumpAndSettle();

        expect(find.byType(WaterScreen), findsOneWidget);
      },
    );

    testWidgets(
      'FAB Quick Add "Log Water" opens AddWaterScreen and updates Home Water tile on save',
      (tester) async {
        final waterProvider = WaterProvider(
          MockWaterService(
            simulatedDelay: Duration.zero,
            clock: () => DateTime(2026, 11, 30, 14, 0),
          ),
        );

        await tester.pumpWidget(buildShellApp(waterProvider));
        await tester.pumpAndSettle();

        expect(find.text('1.2'), findsOneWidget);

        await tester.tap(find.byKey(const Key('main_shell_fab')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Log Water'));
        await tester.pumpAndSettle();
        expect(find.byType(AddWaterScreen), findsOneWidget);

        // Select 500 mL and save -> 1.2 L + 0.5 L = 1.7 L on Home!
        await tester.tap(find.byKey(const Key('add_water_chip_500')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('add_water_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(MainShell), findsOneWidget);
        expect(find.text('1.7'), findsOneWidget);
      },
    );
  });
}
