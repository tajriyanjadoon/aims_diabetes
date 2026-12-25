import 'dart:async';

import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/models/risk_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/risk_provider.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_risk_service.dart';
import 'package:aims_diabetes/services/risk_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

/// Spy wrapper around [MockRiskService] to count invocations and control
/// completion timing for duplicate-request guard tests.
class _GatedRiskService implements RiskService {
  _GatedRiskService(this._delegate);

  final MockRiskService _delegate;

  Completer<void>? loadGate;
  Completer<void>? submitGate;

  int getQuestionsCalls = 0;
  int getLatestCalls = 0;
  int scoreAnswersCalls = 0;
  int saveResultCalls = 0;

  @override
  Future<List<RiskQuestion>> getQuestions() async {
    getQuestionsCalls++;
    if (loadGate != null) await loadGate!.future;
    return _delegate.getQuestions();
  }

  @override
  Future<RiskResult?> getLatestResult() async {
    getLatestCalls++;
    return _delegate.getLatestResult();
  }

  @override
  Future<RiskResult> scoreAnswers(Map<String, String> answersByQuestionId) async {
    scoreAnswersCalls++;
    if (submitGate != null) await submitGate!.future;
    return _delegate.scoreAnswers(answersByQuestionId);
  }

  @override
  Future<RiskResult> saveResult(RiskResult result) async {
    saveResultCalls++;
    return _delegate.saveResult(result);
  }
}

void main() {
  final testClockNow = DateTime.now().subtract(const Duration(hours: 1));

  MockRiskService createService({
    bool simulateError = false,
    String simulatedErrorMessage = 'Mock risk error',
  }) {
    return MockRiskService(
      simulatedDelay: Duration.zero,
      simulateError: simulateError,
      simulatedErrorMessage: simulatedErrorMessage,
      clock: () => testClockNow,
    );
  }

  void answerAllModerate(RiskProvider provider) {
    provider.selectOption('q1_age', 'age_50_59'); // 2
    provider.selectOption('q2_sex', 'sex_man'); // 1
    provider.selectOption('q3_gestational', 'gestational_no'); // 0
    provider.selectOption('q4_family_history', 'family_yes'); // 1
    provider.selectOption('q5_high_bp', 'bp_no'); // 0
    provider.selectOption('q6_activity', 'active_yes'); // 0
    provider.selectOption('q7_bmi', 'bmi_obese'); // 2 -> total 6 (Moderate)
  }

  group('RiskProvider', () {
    test('loadInitial loads 7 questions + latestResult, sets hasLoaded, and guards concurrent calls',
        () async {
      final spy = _GatedRiskService(createService());
      spy.loadGate = Completer<void>();

      final provider = RiskProvider(spy);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.questions, isEmpty);
      expect(provider.latestResult, isNull);
      expect(provider.currentQuestion, isNull);
      expect(provider.progress, 0.0);

      final first = provider.loadInitial();
      final second = provider.loadInitial();

      expect(provider.isLoading, isTrue);
      expect(spy.getQuestionsCalls, 1);

      spy.loadGate!.complete();
      await Future.wait([first, second]);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.questions, hasLength(7));
      expect(provider.latestResult, isNotNull);
      expect(provider.latestResult!.score, 3);
      expect(provider.latestResult!.riskLevel, RiskLevel.low);
      expect(provider.currentQuestion?.id, 'q1_age');
      expect(provider.progress, closeTo(1 / 7, 0.001));
    });

    test('loadInitial(userBmi: ...) pre-selects matching Q7 BMI bracket and remains overridable',
        () async {
      final cases = <(double, String, int)>[
        (22.4, 'bmi_healthy', 0),
        (25.9, 'bmi_overweight', 1),
        (33.5, 'bmi_obese', 2),
        (41.2, 'bmi_severely_obese', 3),
      ];

      for (final (bmi, expectedOptionId, expectedPoints) in cases) {
        final provider = RiskProvider(createService());
        await provider.loadInitial(userBmi: bmi);

        expect(provider.answers['q7_bmi'], expectedOptionId);
        expect(provider.currentScore, expectedPoints);

        // User can override pre-filled BMI selection.
        provider.selectOption('q7_bmi', 'bmi_healthy');
        expect(provider.answers['q7_bmi'], 'bmi_healthy');
        expect(provider.currentScore, 0);
      }
    });

    test('selectOption updates answers, currentScore, and flips canContinue',
        () async {
      final provider = RiskProvider(createService());
      await provider.loadInitial();

      expect(provider.selectedOptionIdForCurrent, isNull);
      expect(provider.canContinue, isFalse);
      expect(provider.currentScore, 0);

      provider.selectOption('q1_age', 'age_50_59');

      expect(provider.selectedOptionIdForCurrent, 'age_50_59');
      expect(provider.canContinue, isTrue);
      expect(provider.currentScore, 2);
    });

    test('nextStep and previousStep respect bounds and drive progress & isLastStep',
        () async {
      final provider = RiskProvider(createService());
      await provider.loadInitial();

      // Lower bound clamp
      provider.previousStep();
      expect(provider.currentStepIndex, 0);
      expect(provider.isLastStep, isFalse);
      expect(provider.progress, closeTo(1 / 7, 0.001));

      // Step through all 7 questions
      for (var i = 1; i < 7; i++) {
        provider.nextStep();
        expect(provider.currentStepIndex, i);
        expect(provider.progress, closeTo((i + 1) / 7, 0.001));
      }

      expect(provider.isLastStep, isTrue);
      expect(provider.progress, 1.0);

      // Upper bound clamp
      provider.nextStep();
      expect(provider.currentStepIndex, 6);
      expect(provider.isLastStep, isTrue);

      // Step back
      provider.previousStep();
      expect(provider.currentStepIndex, 5);
      expect(provider.isLastStep, isFalse);
      expect(provider.progress, closeTo(6 / 7, 0.001));
    });

    test('submit sets draftResult without changing latestResult, and saveResult persists it',
        () async {
      final provider = RiskProvider(createService());
      await provider.loadInitial();

      final initialLatest = provider.latestResult;
      expect(initialLatest?.score, 3);
      expect(initialLatest?.riskLevel, RiskLevel.low);

      answerAllModerate(provider);

      final submitted = await provider.submit();
      expect(submitted, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, isNull);

      // Draft preview is updated to Moderate (6/11)...
      expect(provider.draftResult, isNotNull);
      expect(provider.draftResult!.score, 6);
      expect(provider.draftResult!.riskLevel, RiskLevel.moderate);
      expect(provider.draftResult!.atRisk, isTrue);

      // ...while latestResult remains untouched until saveResult().
      expect(provider.latestResult?.id, initialLatest?.id);
      expect(provider.latestResult?.score, 3);
      expect(provider.latestResult?.riskLevel, RiskLevel.low);

      final saved = await provider.saveResult();
      expect(saved, isTrue);
      expect(provider.isSubmitting, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.latestResult, isNotNull);
      expect(provider.latestResult!.id, greaterThan(0));
      expect(provider.latestResult!.score, 6);
      expect(provider.latestResult!.riskLevel, RiskLevel.moderate);
    });

    test('retake / resetDraft clears answers & draftResult and resets step to 0',
        () async {
      final provider = RiskProvider(createService());
      await provider.loadInitial();

      answerAllModerate(provider);
      provider.nextStep();
      provider.nextStep();
      await provider.submit();

      expect(provider.currentStepIndex, 2);
      expect(provider.answers, isNotEmpty);
      expect(provider.draftResult, isNotNull);
      final persistedBeforeRetake = provider.latestResult;

      provider.retake();

      expect(provider.currentStepIndex, 0);
      expect(provider.answers, isEmpty);
      expect(provider.draftResult, isNull);
      expect(provider.currentScore, 0);
      expect(provider.canContinue, isFalse);
      expect(provider.questions, hasLength(7));
      expect(provider.latestResult?.id, persistedBeforeRetake?.id);
    });

    test('clear resets all provider state', () async {
      final provider = RiskProvider(createService());
      await provider.loadInitial();
      answerAllModerate(provider);
      provider.nextStep();
      await provider.submit();

      provider.clear();

      expect(provider.questions, isEmpty);
      expect(provider.currentStepIndex, 0);
      expect(provider.answers, isEmpty);
      expect(provider.draftResult, isNull);
      expect(provider.latestResult, isNull);
      expect(provider.isLoading, isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, isNull);
    });

    test('isSubmitting guards duplicate concurrent submit calls', () async {
      final spy = _GatedRiskService(createService());
      final provider = RiskProvider(spy);
      await provider.loadInitial();
      answerAllModerate(provider);

      spy.submitGate = Completer<void>();

      final first = provider.submit();
      final second = provider.submit();

      expect(provider.isSubmitting, isTrue);
      expect(spy.scoreAnswersCalls, 1);

      spy.submitGate!.complete();
      final results = await Future.wait([first, second]);

      expect(results[0], isTrue);
      expect(results[1], isFalse);
      expect(provider.isSubmitting, isFalse);
      expect(spy.scoreAnswersCalls, 1);
    });

    test('error paths set errorMessage on loadInitial, submit, and saveResult',
        () async {
      const customError = 'Risk backend unavailable';
      final failingProvider = RiskProvider(
        createService(
          simulateError: true,
          simulatedErrorMessage: customError,
        ),
      );

      await failingProvider.loadInitial();
      expect(failingProvider.isLoading, isFalse);
      expect(failingProvider.hasLoaded, isFalse);
      expect(failingProvider.errorMessage, customError);

      final submitOk = await failingProvider.submit();
      expect(submitOk, isFalse);
      expect(failingProvider.isSubmitting, isFalse);
      expect(failingProvider.errorMessage, customError);

      // saveResult without a draftResult sets an error cleanly
      final saveWithoutDraft = await failingProvider.saveResult();
      expect(saveWithoutDraft, isFalse);
      expect(failingProvider.errorMessage, isNotNull);
    });
  });

  group('performLogout integration', () {
    testWidgets('clears RiskProvider alongside AuthProvider.logout()',
        (tester) async {
      final authProvider = AuthProvider(MockAuthService());
      await authProvider.initialize();
      final riskProvider = RiskProvider(createService());
      await riskProvider.loadInitial();
      answerAllModerate(riskProvider);
      await riskProvider.submit();

      expect(riskProvider.hasLoaded, isTrue);
      expect(riskProvider.latestResult, isNotNull);
      expect(riskProvider.draftResult, isNotNull);

      late BuildContext capturedContext;
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
            ChangeNotifierProvider<RiskProvider>.value(value: riskProvider),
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

      expect(riskProvider.hasLoaded, isFalse);
      expect(riskProvider.questions, isEmpty);
      expect(riskProvider.answers, isEmpty);
      expect(riskProvider.draftResult, isNull);
      expect(riskProvider.latestResult, isNull);
      expect(authProvider.isAuthenticated, isFalse);
    });
  });
}
