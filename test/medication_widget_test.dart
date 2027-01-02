import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/medication/add_medication_screen.dart';
import 'package:aims_diabetes/screens/medication/medication_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapWithMedicationProvider(
  MedicationProvider provider,
  Widget child, {
  ThemeMode themeMode = ThemeMode.light,
}) {
  return ChangeNotifierProvider<MedicationProvider>.value(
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
  group('MedicationScreen widget tests', () {
    testWidgets(
      'populated state renders 92% weekly pill, 11/12 hero card, 3 today doses, and 2 regimens',
      (tester) async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Medications'), findsOneWidget);
        expect(find.byKey(const Key('medication_weekly_pill')), findsOneWidget);
        expect(find.text('92% this week'), findsOneWidget);

        // Hero adherence card
        expect(find.byKey(const Key('medication_summary_card')), findsOneWidget);
        expect(find.text('11 / 12'), findsOneWidget);
        expect(find.text('doses'), findsOneWidget);
        expect(
          find.text('Great adherence this week — keep it up'),
          findsOneWidget,
        );

        // Today's schedule (3 doses)
        expect(find.text("Today's schedule"), findsOneWidget);
        expect(
          find.byKey(const Key('medication_today_schedule_card')),
          findsOneWidget,
        );
        expect(find.text('500 mg · 8:00 AM'), findsOneWidget);
        expect(find.text('1000 IU · 9:00 AM'), findsOneWidget);
        expect(find.text('500 mg · 8:00 PM'), findsOneWidget);

        // My medications (2 regimens)
        expect(find.text('My medications'), findsOneWidget);
        expect(
          find.byKey(const Key('medication_my_medications_card')),
          findsOneWidget,
        );
        expect(find.text('500 mg · Twice daily'), findsOneWidget);
        expect(find.text('1000 IU · Once daily'), findsOneWidget);

        // Sticky add button
        expect(find.byKey(const Key('medication_add_button')), findsOneWidget);
      },
    );

    testWidgets(
      'empty state renders EmptyState with "+ Add medication" CTA',
      (tester) async {
        final service = MockMedicationService(
          initialMedications: const [],
          initialDoses: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('No medications yet'), findsOneWidget);
        expect(find.text('+ Add medication'), findsOneWidget);
        expect(find.byKey(const Key('medication_add_button')), findsNothing);
      },
    );

    testWidgets(
      'toggling a pending dose updates taken count, hero card, and weekly pill',
      (tester) async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        final pendingDose = provider.pendingDoses.single;
        await tester.tap(
          find.byKey(Key('medication_dose_tile_${pendingDose.id}')),
        );
        await tester.pumpAndSettle();

        expect(provider.todayTaken, 3);
        expect(provider.todayTotal, 3);
        expect(provider.weeklyTaken, 12);
        expect(provider.weeklyTotal, 12);
        expect(provider.weeklyAdherencePercent, 100);
        expect(find.text('100% this week'), findsOneWidget);
        expect(find.text('12 / 12'), findsOneWidget);
      },
    );

    testWidgets(
      'trailing trash icon prompts confirmation and deletes medication on confirm',
      (tester) async {
        final service = _SpyMedicationService();
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        final target = provider.medications.first;
        final deleteFinder =
            find.byKey(Key('medication_delete_button_${target.id}'));
        await tester.ensureVisible(deleteFinder);
        await tester.pumpAndSettle();
        expect(deleteFinder, findsOneWidget);

        // Cancel keeps the medication untouched
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        expect(find.text('Delete medication?'), findsOneWidget);
        expect(find.text("This can't be undone."), findsOneWidget);

        await tester.tap(
          find.byKey(const Key('medication_cancel_delete_button')),
        );
        await tester.pumpAndSettle();
        expect(service.deletedIds, isEmpty);
        expect(provider.medications, hasLength(2));

        // Confirm calls deleteMedication with the right id and updates list
        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('medication_confirm_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(service.deletedIds, [target.id]);
        expect(provider.medications, hasLength(1));
        expect(
          find.byKey(Key('medication_regimen_tile_${target.id}')),
          findsNothing,
        );
      },
    );

    testWidgets(
      'failed direct delete surfaces floating SnackBar and keeps medication',
      (tester) async {
        final service = _SpyMedicationService(
          failDeleteMessage: 'Server unavailable',
        );
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        final target = provider.medications.first;
        final deleteFinder =
            find.byKey(Key('medication_delete_button_${target.id}'));
        await tester.ensureVisible(deleteFinder);
        await tester.pumpAndSettle();

        await tester.tap(deleteFinder);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('medication_confirm_delete_button')),
        );
        await tester.pumpAndSettle();

        expect(service.deletedIds, [target.id]);
        expect(find.text('Server unavailable'), findsOneWidget);
        expect(provider.medications, hasLength(2));
      },
    );
  });

  group('AddMedicationScreen validation & save flow', () {
    testWidgets(
      'rejects empty name and dose without adding to provider',
      (tester) async {
        final service = MockMedicationService(
          initialMedications: const [],
          initialDoses: const [],
          simulatedDelay: Duration.zero,
        );
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const AddMedicationScreen()),
        );

        await tester.tap(find.byKey(const Key('add_medication_save_button')));
        await tester.pump();

        expect(find.text('Enter a medication name'), findsOneWidget);
        expect(find.text('Enter a dose'), findsOneWidget);
        expect(provider.medications, isEmpty);
      },
    );

    testWidgets(
      'valid save from MedicationScreen adds regimen and today doses and pops back',
      (tester) async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);

        await tester.pumpWidget(
          _wrapWithMedicationProvider(provider, const MedicationScreen()),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('medication_add_button')));
        await tester.pumpAndSettle();
        expect(find.byType(AddMedicationScreen), findsOneWidget);

        await tester.enterText(
          find.byKey(const Key('add_medication_name_field')),
          'Atorvastatin',
        );
        await tester.enterText(
          find.byKey(const Key('add_medication_dose_field')),
          '20 mg',
        );
        // Switch frequency to Once daily -> times syncs to 1 slot (8:00 AM)
        await tester.tap(
          find.byKey(const Key('medication_frequency_once_daily')),
        );
        await tester.pump();
        expect(find.text('8:00 AM'), findsOneWidget);

        await tester.tap(find.byKey(const Key('add_medication_save_button')));
        await tester.pumpAndSettle();

        expect(find.text('Medication added'), findsOneWidget);
        expect(find.byType(MedicationScreen), findsOneWidget);
        expect(provider.medications, hasLength(3));
        expect(provider.todayDoses, hasLength(4));
        expect(find.text('Atorvastatin'), findsWidgets);
        expect(find.text('20 mg · Once daily'), findsOneWidget);
      },
    );
  });

  group('Dashboard & MainShell medication integration', () {
    Widget buildShellApp(MedicationProvider medicationProvider) {
      final authProvider = AuthProvider(MockAuthService());
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      final glucoseProvider = GlucoseProvider(
        MockGlucoseService(simulatedDelay: Duration.zero),
      );
      final waterProvider = WaterProvider(
        MockWaterService(simulatedDelay: Duration.zero),
      );
      final exerciseProvider = ExerciseProvider(
        MockExerciseService(simulatedDelay: Duration.zero),
      );
      return MultiProvider(
        providers: [
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider,
          ),
          ChangeNotifierProvider<GlucoseProvider>.value(value: glucoseProvider),
          ChangeNotifierProvider<WaterProvider>.value(value: waterProvider),
          ChangeNotifierProvider<ExerciseProvider>.value(
            value: exerciseProvider,
          ),
          ChangeNotifierProvider<MedicationProvider>.value(
            value: medicationProvider,
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          home: const MainShell(),
        ),
      );
    }

    testWidgets(
      'Home Medication tile and RemindersCard reflect MedicationProvider and update on dose toggle',
      (tester) async {
        final medicationProvider = MedicationProvider(
          MockMedicationService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(buildShellApp(medicationProvider));
        await tester.pumpAndSettle();

        // Home tile shows live 2/3 from MedicationProvider
        expect(
          find.byKey(const Key('dashboard_medication_tile')),
          findsOneWidget,
        );
        expect(find.text('2/3'), findsOneWidget);

        // Reminders card merges live pending Metformin 500 mg (8:00 PM)
        // alongside non-medication reminders (water & meal).
        expect(find.text('Metformin 500 mg'), findsOneWidget);
        expect(find.text('8:00 PM'), findsOneWidget);
        expect(find.text('Drink a glass of water'), findsOneWidget);
        expect(find.text('Log your lunch'), findsOneWidget);

        // Scroll slightly so row 2 of the 2x2 summary grid sits clear of the
        // bottom bar / FAB in the default 800x600 test viewport.
        await tester.drag(
          find.byType(SingleChildScrollView).first,
          const Offset(0, -180),
        );
        await tester.pumpAndSettle();

        // Tap Home Medication tile -> opens MedicationScreen
        await tester.tap(find.byKey(const Key('dashboard_medication_tile')));
        await tester.pumpAndSettle();
        expect(find.byType(MedicationScreen), findsOneWidget);

        // Toggle the pending dose -> 3/3 taken
        final pendingDose = medicationProvider.pendingDoses.single;
        await tester.tap(
          find.byKey(Key('medication_dose_tile_${pendingDose.id}')),
        );
        await tester.pumpAndSettle();

        // Pop back to Home -> tile shows 3/3 and pending medication reminder is gone
        await tester.tap(find.byKey(const Key('medication_back_button')));
        await tester.pumpAndSettle();

        expect(find.byType(MainShell), findsOneWidget);
        expect(find.text('3/3'), findsOneWidget);
        expect(find.text('Metformin 500 mg'), findsNothing);
        expect(find.text('Drink a glass of water'), findsOneWidget);
        expect(find.text('Log your lunch'), findsOneWidget);
      },
    );

    testWidgets(
      'FAB Quick Add "Log Medication" opens MedicationScreen',
      (tester) async {
        final medicationProvider = MedicationProvider(
          MockMedicationService(simulatedDelay: Duration.zero),
        );

        await tester.pumpWidget(buildShellApp(medicationProvider));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('main_shell_fab')));
        await tester.pumpAndSettle();
        expect(find.text('Log Medication'), findsOneWidget);

        await tester.ensureVisible(find.text('Log Medication'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Log Medication'));
        await tester.pumpAndSettle();
        expect(find.byType(MedicationScreen), findsOneWidget);
      },
    );
  });
}

class _SpyMedicationService extends MockMedicationService {
  _SpyMedicationService({this.failDeleteMessage})
      : super(simulatedDelay: Duration.zero);

  final String? failDeleteMessage;
  final List<int> deletedIds = <int>[];

  @override
  Future<void> deleteMedication(int id) async {
    deletedIds.add(id);
    if (failDeleteMessage != null) {
      throw ApiException(failDeleteMessage!, statusCode: 500);
    }
    return super.deleteMedication(id);
  }
}
