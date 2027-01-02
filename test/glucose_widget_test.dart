import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/glucose_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/glucose/add_glucose_reading_screen.dart';
import 'package:aims_diabetes/screens/glucose/glucose_history_screen.dart';
import 'package:aims_diabetes/screens/glucose/glucose_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapWithGlucoseProvider(
  GlucoseProvider provider,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<GlucoseProvider>.value(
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
  group('GlucoseScreen widget tests', () {
    testWidgets(
      'populated state renders current reading, 7-day chart, stat tiles, and recent readings',
      (tester) async {
        final service = MockGlucoseService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 18, 0),
        );
        final provider = GlucoseProvider(service);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Glucose'), findsOneWidget);
        expect(find.byKey(const Key('glucose_unit_pill')), findsOneWidget);

        // Current reading card
        expect(
          find.byKey(const Key('glucose_current_reading_card')),
          findsOneWidget,
        );
        expect(find.text('Current reading'), findsOneWidget);
        expect(find.text('Target range 70–140 mg/dL'), findsOneWidget);

        // 7-day chart card
        expect(
          find.byKey(const Key('glucose_trend_chart_card')),
          findsOneWidget,
        );
        expect(find.text('Last 7 days'), findsOneWidget);
        expect(find.text('Avg 118'), findsOneWidget);

        // 3 stat tiles
        expect(find.byKey(const Key('glucose_stats_row')), findsOneWidget);
        expect(find.text('Average'), findsOneWidget);
        expect(find.text('86'), findsOneWidget);
        expect(find.text('/day'), findsOneWidget);

        // Recent readings list + sticky Add button
        expect(find.text('Recent readings'), findsOneWidget);
        expect(
          find.byKey(const Key('glucose_recent_readings_card')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('glucose_add_reading_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'empty state renders EmptyState with "+ Add first reading" CTA',
      (tester) async {
        final service = MockGlucoseService(
          initialReadings: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = GlucoseProvider(service);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('No readings yet'), findsOneWidget);
        expect(
          find.text(
            'Start logging your blood glucose and your trends will show up here.',
          ),
          findsOneWidget,
        );
        expect(find.text('+ Add first reading'), findsOneWidget);
        expect(
          find.byKey(const Key('glucose_add_reading_button')),
          findsNothing,
        );
      },
    );

    testWidgets('error state shows ErrorState with retry button',
        (tester) async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Could not load glucose logs',
      );
      final provider = GlucoseProvider(service);

      await tester.pumpWidget(
        _wrapWithGlucoseProvider(provider, const GlucoseScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('Could not load glucose logs'), findsOneWidget);
      expect(find.text('Try Again'), findsOneWidget);
    });
  });

  group('AddGlucoseReadingScreen validation & save flow', () {
    testWidgets(
      'rejects empty and out-of-range values without adding to provider',
      (tester) async {
        final service = MockGlucoseService(
          initialReadings: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = GlucoseProvider(service);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const AddGlucoseReadingScreen()),
        );

        // 1) Empty input
        await tester.tap(find.byKey(const Key('add_glucose_save_button')));
        await tester.pump();
        expect(find.text('Enter a glucose value'), findsOneWidget);
        expect(provider.readings, isEmpty);

        // 2) Below plausible range (< 20)
        await tester.enterText(
          find.byKey(const Key('add_glucose_value_field')),
          '15',
        );
        await tester.tap(find.byKey(const Key('add_glucose_save_button')));
        await tester.pump();
        expect(
          find.text('Value must be between 20 and 600 mg/dL'),
          findsOneWidget,
        );
        expect(provider.readings, isEmpty);

        // 3) Above plausible range (> 600)
        await tester.enterText(
          find.byKey(const Key('add_glucose_value_field')),
          '650',
        );
        await tester.tap(find.byKey(const Key('add_glucose_save_button')));
        await tester.pump();
        expect(
          find.text('Value must be between 20 and 600 mg/dL'),
          findsOneWidget,
        );
        expect(provider.readings, isEmpty);
      },
    );

    testWidgets(
      'valid save from GlucoseScreen adds reading, pops back, and updates list',
      (tester) async {
        final earlier = DateTime.now().subtract(const Duration(hours: 2));
        final service = MockGlucoseService(
          simulatedDelay: Duration.zero,
          initialReadings: [
            GlucoseLog(
              id: 1,
              userId: 'mock_user_1',
              measurementType: 'Fasting',
              glucoseValue: 112.0,
              status: 'In range',
              recordedAt: earlier,
            ),
          ],
        );
        final provider = GlucoseProvider(service);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseScreen()),
        );
        await tester.pumpAndSettle();

        final initialCount = provider.readings.length;

        // Open AddGlucoseReadingScreen from sticky bottom button
        await tester.tap(find.byKey(const Key('glucose_add_reading_button')));
        await tester.pumpAndSettle();
        expect(find.text('Add Reading'), findsOneWidget);

        // Enter valid glucose value, select "After meal", and add a note
        await tester.enterText(
          find.byKey(const Key('add_glucose_value_field')),
          '135',
        );
        await tester.tap(find.text('After meal'));
        await tester.pump();
        await tester.enterText(
          find.byKey(const Key('add_glucose_notes_field')),
          'Post-lunch check',
        );

        // Save
        await tester.tap(find.byKey(const Key('add_glucose_save_button')));
        await tester.pumpAndSettle();

        // Back on GlucoseScreen with SnackBar + updated provider state
        expect(find.text('Reading added'), findsOneWidget);
        expect(find.byType(GlucoseScreen), findsOneWidget);
        expect(provider.readings, hasLength(initialCount + 1));
        expect(provider.latestReading?.glucoseValue, 135.0);
        expect(provider.latestReading?.measurementType, 'After meal');
        expect(provider.latestReading?.notes, 'Post-lunch check');
      },
    );
  });

  group('Dashboard & MainShell glucose navigation wiring', () {
    Widget buildShellApp(GlucoseProvider glucoseProvider) {
      final authProvider = AuthProvider(MockAuthService());
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider,
          ),
          ChangeNotifierProvider<GlucoseProvider>.value(value: glucoseProvider),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const MainShell(),
        ),
      );
    }

    testWidgets('Home GlucoseCard opens GlucoseScreen', (tester) async {
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(buildShellApp(glucoseProvider));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dashboard_glucose_card')));
      await tester.pumpAndSettle();

      expect(find.byType(GlucoseScreen), findsOneWidget);
    });

    testWidgets('Quick Actions "Log Sugar" opens AddGlucoseReadingScreen',
        (tester) async {
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );

      await tester.pumpWidget(buildShellApp(glucoseProvider));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Log Sugar'));
      await tester.pumpAndSettle();

      expect(find.byType(AddGlucoseReadingScreen), findsOneWidget);
    });

    testWidgets(
      'FAB Quick Add "Log Blood Glucose" opens AddGlucoseReadingScreen',
      (tester) async {
        final glucoseProvider = GlucoseProvider(
          MockGlucoseService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(buildShellApp(glucoseProvider));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('main_shell_fab')));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Log Blood Glucose'));
        await tester.pumpAndSettle();

        expect(find.byType(AddGlucoseReadingScreen), findsOneWidget);
      },
    );
  });

  group('Glucose delete reading UI flow', () {
    testWidgets(
      'GlucoseScreen shows confirm dialog, cancels safely, and deletes the exact reading on confirm',
      (tester) async {
        final now = DateTime.now();
        final spyService = _SpyDeleteGlucoseService(
          initialReadings: [
            GlucoseLog(
              id: 42,
              userId: 'u1',
              measurementType: 'Fasting',
              glucoseValue: 112.0,
              status: 'In range',
              recordedAt: now.subtract(const Duration(minutes: 30)),
            ),
            GlucoseLog(
              id: 41,
              userId: 'u1',
              measurementType: 'After meal',
              glucoseValue: 148.0,
              status: 'High',
              recordedAt: now.subtract(const Duration(hours: 3)),
            ),
          ],
        );
        final provider = GlucoseProvider(spyService);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseScreen()),
        );
        await tester.pumpAndSettle();

        final deleteBtn = find.byKey(const Key('glucose_delete_button_42'));
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        // Confirm dialog copy and actions match specification.
        expect(find.text('Delete reading?'), findsOneWidget);
        expect(find.text("This can't be undone."), findsOneWidget);
        expect(find.text('Cancel'), findsOneWidget);
        expect(find.text('Delete'), findsOneWidget);

        // Canceling must NOT delete.
        await tester.tap(find.byKey(const Key('glucose_cancel_delete_button')));
        await tester.pumpAndSettle();
        expect(find.text('Delete reading?'), findsNothing);
        expect(spyService.deletedIds, isEmpty);
        expect(provider.readings, hasLength(2));

        // Confirming calls deleteReading(42) and refreshes list via provider.
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('glucose_confirm_delete_button')));
        await tester.pumpAndSettle();

        expect(spyService.deletedIds, [42]);
        expect(provider.readings, hasLength(1));
        expect(provider.readings.single.id, 41);
        expect(find.byKey(const Key('glucose_delete_button_42')), findsNothing);
      },
    );

    testWidgets(
      'GlucoseHistoryScreen shows confirm dialog and deletes the exact reading on confirm',
      (tester) async {
        final now = DateTime.now();
        final spyService = _SpyDeleteGlucoseService(
          initialReadings: [
            GlucoseLog(
              id: 77,
              userId: 'u1',
              measurementType: 'Before meal',
              glucoseValue: 105.0,
              status: 'In range',
              recordedAt: now.subtract(const Duration(minutes: 20)),
            ),
            GlucoseLog(
              id: 76,
              userId: 'u1',
              measurementType: 'Bedtime',
              glucoseValue: 118.0,
              status: 'In range',
              recordedAt: now.subtract(const Duration(days: 1)),
            ),
          ],
        );
        final provider = GlucoseProvider(spyService);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseHistoryScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('2 readings'), findsOneWidget);

        final deleteBtn = find.byKey(const Key('glucose_delete_button_77'));
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        expect(find.text('Delete reading?'), findsOneWidget);
        expect(find.text("This can't be undone."), findsOneWidget);

        await tester.tap(find.byKey(const Key('glucose_confirm_delete_button')));
        await tester.pumpAndSettle();

        expect(spyService.deletedIds, [77]);
        expect(provider.readings, hasLength(1));
        expect(provider.readings.single.id, 76);
        expect(find.text('1 reading'), findsOneWidget);
      },
    );

    testWidgets(
      'Delete failure shows SnackBar with ApiException message and keeps reading intact',
      (tester) async {
        final now = DateTime.now();
        final failingService = _SpyDeleteGlucoseService(
          deleteError: ApiException(
            'Unable to delete reading on server.',
            statusCode: 500,
          ),
          initialReadings: [
            GlucoseLog(
              id: 91,
              userId: 'u1',
              measurementType: 'Fasting',
              glucoseValue: 110.0,
              status: 'In range',
              recordedAt: now.subtract(const Duration(minutes: 15)),
            ),
          ],
        );
        final provider = GlucoseProvider(failingService);

        await tester.pumpWidget(
          _wrapWithGlucoseProvider(provider, const GlucoseHistoryScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('glucose_delete_button_91')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('glucose_confirm_delete_button')));
        await tester.pumpAndSettle();

        expect(failingService.deletedIds, [91]);
        expect(find.text('Unable to delete reading on server.'), findsOneWidget);
        expect(provider.readings, hasLength(1));
        expect(provider.readings.single.id, 91);
      },
    );
  });
}

class _SpyDeleteGlucoseService extends MockGlucoseService {
  _SpyDeleteGlucoseService({
    super.initialReadings,
    this.deleteError,
  }) : super(simulatedDelay: Duration.zero);

  final ApiException? deleteError;
  final List<int> deletedIds = [];

  @override
  Future<void> deleteReading(int id) async {
    deletedIds.add(id);
    if (deleteError != null) {
      throw deleteError!;
    }
    return super.deleteReading(id);
  }
}
