import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/risk_provider.dart';
import 'package:aims_diabetes/screens/dashboard/home_screen.dart';
import 'package:aims_diabetes/screens/risk_assessment/risk_assessment_screen.dart';
import 'package:aims_diabetes/screens/risk_assessment/risk_results_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_risk_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

void main() {
  final testClockNow = DateTime.now().subtract(const Duration(minutes: 5));

  RiskProvider createRiskProvider({
    bool simulateError = false,
  }) {
    return RiskProvider(
      MockRiskService(
        simulatedDelay: Duration.zero,
        simulateError: simulateError,
        clock: () => testClockNow,
      ),
    );
  }

  Widget wrapWithRisk(
    RiskProvider provider,
    Widget child, {
    ThemeMode themeMode = ThemeMode.light,
  }) {
    return ChangeNotifierProvider<RiskProvider>.value(
      value: provider,
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: themeMode,
        home: child,
      ),
    );
  }

  Future<Widget> buildHomeHarness({
    required RiskProvider riskProvider,
  }) async {
    final authProvider = AuthProvider(MockAuthService());
    await authProvider.initialize();
    final dashboardProvider = DashboardProvider(
      MockDashboardService(simulatedDelay: Duration.zero),
    );

    return MultiProvider(
      providers: [
        ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
        ChangeNotifierProvider<DashboardProvider>.value(
          value: dashboardProvider,
        ),
        ChangeNotifierProvider<RiskProvider>.value(value: riskProvider),
      ],
      child: MaterialApp(
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        home: const Scaffold(body: HomeScreen()),
      ),
    );
  }

  group('RiskAssessmentScreen', () {
    testWidgets(
      'renders step 1, enables Continue after selection, updates progress, and submits all 7 steps to RiskResultsScreen',
      (tester) async {
        final provider = createRiskProvider();

        await tester.pumpWidget(
          wrapWithRisk(provider, const RiskAssessmentScreen()),
        );
        await tester.pumpAndSettle();

        expect(find.text('Risk Assessment'), findsOneWidget);
        expect(find.text('Step 1 / 7'), findsOneWidget);
        expect(find.text('QUESTION 1 OF 7'), findsOneWidget);
        expect(find.text('What is your age range?'), findsOneWidget);
        expect(
          find.byKey(const Key('risk_questionnaire_disclaimer')),
          findsOneWidget,
        );

        // Progress starts at 1/7
        final step1Fill = tester.widget<FractionallySizedBox>(
          find.byKey(const Key('risk_progress_fill')),
        );
        expect(step1Fill.widthFactor, closeTo(1 / 7, 0.001));

        // Continue is disabled until an option is selected
        await tester.tap(find.byKey(const Key('risk_continue_button')));
        await tester.pumpAndSettle();
        expect(find.text('Step 1 / 7'), findsOneWidget);

        // Step through all 7 questions with a Moderate answer set (score = 6)
        const selections = <String>[
          'age_50_59', // Q1: 2
          'sex_man', // Q2: 1
          'gestational_no', // Q3: 0
          'family_yes', // Q4: 1
          'bp_no', // Q5: 0
          'active_yes', // Q6: 0
          'bmi_obese', // Q7: 2 -> total 6 (Moderate)
        ];

        for (var i = 0; i < selections.length; i++) {
          expect(find.text('Step ${i + 1} / 7'), findsOneWidget);
          final fill = tester.widget<FractionallySizedBox>(
            find.byKey(const Key('risk_progress_fill')),
          );
          expect(fill.widthFactor, closeTo((i + 1) / 7, 0.001));

          final optionFinder = find.byKey(Key('risk_option_${selections[i]}'));
          await tester.ensureVisible(optionFinder);
          await tester.pumpAndSettle();
          await tester.tap(optionFinder);
          await tester.pumpAndSettle();

          if (i == selections.length - 1) {
            expect(find.text('See result'), findsOneWidget);
          } else {
            expect(find.text('Continue'), findsOneWidget);
          }

          await tester.tap(find.byKey(const Key('risk_continue_button')));
          await tester.pumpAndSettle();
        }

        // Submitting step 7 pushes RiskResultsScreen with the computed Moderate preview.
        expect(find.byType(RiskResultsScreen), findsOneWidget);
        expect(find.text('Moderate Risk'), findsOneWidget);
        expect(find.text('Your score: 6 out of 11 points'), findsOneWidget);
      },
    );

    testWidgets('Back navigates to previous step and pops on step 0',
        (tester) async {
      final provider = createRiskProvider();

      await tester.pumpWidget(
        ChangeNotifierProvider<RiskProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('launch_risk_btn'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RiskAssessmentScreen(),
                        ),
                      );
                    },
                    child: const Text('Root Screen'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('launch_risk_btn')));
      await tester.pumpAndSettle();

      // Advance from step 1 to step 2
      await tester.tap(find.byKey(const Key('risk_option_age_40_49')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('risk_continue_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 2 / 7'), findsOneWidget);

      // Back returns to step 1
      await tester.tap(find.byKey(const Key('risk_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Step 1 / 7'), findsOneWidget);

      // Back on step 1 pops back to root
      await tester.tap(find.byKey(const Key('risk_back_button')));
      await tester.pumpAndSettle();
      expect(find.text('Root Screen'), findsOneWidget);
    });

    testWidgets(
      'renders gracefully without RiskProvider (ProviderNotFoundException guard)',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AppTheme.light,
            darkTheme: AppTheme.dark,
            themeMode: ThemeMode.dark,
            home: const RiskAssessmentScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Risk Assessment'), findsOneWidget);
        expect(find.text('Assessment unavailable'), findsOneWidget);
      },
    );
  });

  group('Home entry points & live RiskCard update', () {
    testWidgets('Quick Actions "Risk Test" tile opens RiskAssessmentScreen',
        (tester) async {
      final riskProvider = createRiskProvider();
      await tester.pumpWidget(
        await buildHomeHarness(riskProvider: riskProvider),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Risk Test'));
      await tester.pumpAndSettle();

      expect(find.byType(RiskAssessmentScreen), findsOneWidget);
      expect(find.text('Step 1 / 7'), findsOneWidget);
    });

    testWidgets(
      'dashboard_risk_retake opens questionnaire and saving updates Home RiskCard live',
      (tester) async {
        final riskProvider = createRiskProvider();
        await tester.pumpWidget(
          await buildHomeHarness(riskProvider: riskProvider),
        );
        await tester.pumpAndSettle();

        // Initially seeded Low Risk on Home RiskCard
        expect(find.byKey(const Key('dashboard_risk_card')), findsOneWidget);
        expect(find.text('Low Risk'), findsOneWidget);

        // Scroll to and tap "Retake test"
        await tester.ensureVisible(
          find.byKey(const Key('dashboard_risk_retake')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('dashboard_risk_retake')));
        await tester.pumpAndSettle();

        expect(find.byType(RiskAssessmentScreen), findsOneWidget);

        // Complete all 7 questions with a High Risk answer set (score = 11)
        const highSelections = <String>[
          'age_60_plus', // 3
          'sex_man', // 1
          'gestational_yes', // 1
          'family_yes', // 1
          'bp_yes', // 1
          'active_no', // 1
          'bmi_severely_obese', // 3 -> total 11 (High)
        ];

        for (final optionId in highSelections) {
          final optionFinder = find.byKey(Key('risk_option_$optionId'));
          await tester.ensureVisible(optionFinder);
          await tester.pumpAndSettle();
          await tester.tap(optionFinder);
          await tester.pumpAndSettle();
          await tester.tap(find.byKey(const Key('risk_continue_button')));
          await tester.pumpAndSettle();
        }

        expect(find.byType(RiskResultsScreen), findsOneWidget);
        expect(find.text('High Risk'), findsOneWidget);

        // Tap "Save result" -> returns to Home and updates RiskCard live
        await tester.tap(find.byKey(const Key('risk_results_save_button')));
        await tester.pumpAndSettle();

        expect(find.byType(HomeScreen), findsOneWidget);
        expect(find.byKey(const Key('dashboard_risk_card')), findsOneWidget);
        expect(find.text('High Risk'), findsOneWidget);
      },
    );
  });
}
