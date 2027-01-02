import 'package:aims_diabetes/core/theme/app_colors.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/risk_model.dart';
import 'package:aims_diabetes/providers/risk_provider.dart';
import 'package:aims_diabetes/screens/risk_assessment/risk_results_screen.dart';
import 'package:aims_diabetes/services/mock_risk_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

Widget _wrapWithRiskProvider(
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

void main() {
  final testClockNow = DateTime.now().subtract(const Duration(minutes: 10));

  Future<RiskProvider> buildSeededProvider(Map<String, String> answers) async {
    final service = MockRiskService(
      simulatedDelay: Duration.zero,
      clock: () => testClockNow,
    );
    final provider = RiskProvider(service);
    await provider.loadInitial();
    for (final entry in answers.entries) {
      provider.selectOption(entry.key, entry.value);
    }
    final ok = await provider.submit();
    expect(ok, isTrue);
    return provider;
  }

  const lowAnswers = <String, String>{
    'q1_age': 'age_under_40', // 0
    'q2_sex': 'sex_woman', // 0
    'q3_gestational': 'gestational_no', // 0
    'q4_family_history': 'family_no', // 0
    'q5_high_bp': 'bp_no', // 0
    'q6_activity': 'active_yes', // 0
    'q7_bmi': 'bmi_overweight', // 1 -> total 1 (Low)
  };

  const moderateAnswers = <String, String>{
    'q1_age': 'age_50_59', // 2
    'q2_sex': 'sex_man', // 1
    'q3_gestational': 'gestational_no', // 0
    'q4_family_history': 'family_yes', // 1
    'q5_high_bp': 'bp_no', // 0
    'q6_activity': 'active_yes', // 0
    'q7_bmi': 'bmi_obese', // 2 -> total 6 (Moderate)
  };

  const highAnswers = <String, String>{
    'q1_age': 'age_60_plus', // 3
    'q2_sex': 'sex_man', // 1
    'q3_gestational': 'gestational_yes', // 1
    'q4_family_history': 'family_yes', // 1
    'q5_high_bp': 'bp_yes', // 1
    'q6_activity': 'active_no', // 1
    'q7_bmi': 'bmi_severely_obese', // 3 -> total 11 (High)
  };

  group('RiskResultsScreen — Low, Moderate, and High bands', () {
    final cases = <(String, Map<String, String>, RiskLevel, int, Color)>[
      ('Low', lowAnswers, RiskLevel.low, 1, AppThemeColors.light.successFill),
      (
        'Moderate',
        moderateAnswers,
        RiskLevel.moderate,
        6,
        AppThemeColors.light.warningFill,
      ),
      ('High', highAnswers, RiskLevel.high, 11, AppThemeColors.light.dangerFill),
    ];

    for (final (name, answers, expectedLevel, expectedScore, expectedFill)
        in cases) {
      testWidgets(
        'renders $name Risk hero, highlighted band, 7 breakdown rows summing to score, recommendations, and disclaimer',
        (tester) async {
          final provider = await buildSeededProvider(answers);
          final draft = provider.draftResult!;

          await tester.pumpWidget(
            _wrapWithRiskProvider(provider, const RiskResultsScreen()),
          );
          await tester.pumpAndSettle();

          expect(find.text('Your Result'), findsOneWidget);
          expect(find.text(expectedLevel.label), findsOneWidget);
          expect(
            find.text('Based on the CDC Prediabetes Risk Test'),
            findsOneWidget,
          );
          expect(
            find.text('Your score: $expectedScore out of 11 points'),
            findsOneWidget,
          );

          // Active band segment uses semantic fill; inactive segments use subtle.
          final activeSegment = tester.widget<Container>(
            find.byKey(Key('risk_band_segment_${expectedLevel.key}')),
          );
          final activeDecoration = activeSegment.decoration! as BoxDecoration;
          expect(activeDecoration.color, expectedFill);

          for (final other in RiskLevel.values.where((b) => b != expectedLevel)) {
            final inactiveSegment = tester.widget<Container>(
              find.byKey(Key('risk_band_segment_${other.key}')),
            );
            final inactiveDecoration =
                inactiveSegment.decoration! as BoxDecoration;
            expect(inactiveDecoration.color, isNot(equals(expectedFill)));
          }

          // All 7 breakdown rows render and sum to total score.
          expect(draft.factors, hasLength(7));
          var summed = 0;
          for (final factor in draft.factors) {
            expect(
              find.byKey(Key('risk_breakdown_row_${factor.factorKey}')),
              findsOneWidget,
            );
            summed += factor.points;
          }
          expect(summed, expectedScore);

          // Recommendations & disclaimer render.
          expect(find.text('Recommendations'), findsOneWidget);
          for (var i = 0; i < draft.recommendations.length; i++) {
            expect(find.text(draft.recommendations[i]), findsOneWidget);
          }
          expect(
            find.byKey(const Key('risk_results_disclaimer_banner')),
            findsOneWidget,
          );
          expect(
            find.text(
              'A screening estimate, not a diagnosis. Consult your doctor.',
            ),
            findsOneWidget,
          );
        },
      );
    }
  });

  group('RiskResultsScreen — Actions & Fallbacks', () {
    testWidgets(
      '"Save result" persists draftResult into latestResult and returns to first route',
      (tester) async {
        final provider = await buildSeededProvider(moderateAnswers);
        expect(provider.latestResult?.score, 3);
        expect(provider.draftResult?.score, 6);

        await tester.pumpWidget(
          ChangeNotifierProvider<RiskProvider>.value(
            value: provider,
            child: MaterialApp(
              theme: AppTheme.light,
              home: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const Key('open_results_button'),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => const RiskResultsScreen(),
                          ),
                        );
                      },
                      child: const Text('Home Root'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('open_results_button')));
        await tester.pumpAndSettle();

        expect(find.text('Moderate Risk'), findsOneWidget);

        await tester.tap(find.byKey(const Key('risk_results_save_button')));
        await tester.pumpAndSettle();

        expect(provider.latestResult?.score, 6);
        expect(provider.latestResult?.riskLevel, RiskLevel.moderate);
        expect(find.text('Home Root'), findsOneWidget);
        expect(find.text('Risk assessment result saved'), findsOneWidget);
      },
    );

    testWidgets('"Retake" resets draft and pops back', (tester) async {
      final provider = await buildSeededProvider(highAnswers);
      provider.nextStep();
      expect(provider.draftResult, isNotNull);
      expect(provider.answers, isNotEmpty);

      await tester.pumpWidget(
        ChangeNotifierProvider<RiskProvider>.value(
          value: provider,
          child: MaterialApp(
            theme: AppTheme.light,
            home: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: ElevatedButton(
                    key: const Key('open_results_for_retake'),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => const RiskResultsScreen(),
                        ),
                      );
                    },
                    child: const Text('Questionnaire Stub'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('open_results_for_retake')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('risk_results_retake_button')));
      await tester.pumpAndSettle();

      expect(provider.draftResult, isNull);
      expect(provider.answers, isEmpty);
      expect(provider.currentStepIndex, 0);
      expect(find.text('Questionnaire Stub'), findsOneWidget);
    });

    testWidgets('null draftResult and latestResult shows graceful EmptyState',
        (tester) async {
      final service = MockRiskService(
        seedInitialResult: false,
        simulatedDelay: Duration.zero,
        clock: () => testClockNow,
      );
      final provider = RiskProvider(service);
      await provider.loadInitial();

      await tester.pumpWidget(
        _wrapWithRiskProvider(provider, const RiskResultsScreen()),
      );
      await tester.pumpAndSettle();

      expect(find.text('No risk result yet'), findsOneWidget);
      expect(find.byKey(const Key('risk_results_save_button')), findsNothing);
    });

    testWidgets('renders gracefully without RiskProvider (ProviderNotFoundException guard)',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          darkTheme: AppTheme.dark,
          themeMode: ThemeMode.dark,
          home: const RiskResultsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Your Result'), findsOneWidget);
      expect(find.text('No risk result yet'), findsOneWidget);
    });
  });
}
