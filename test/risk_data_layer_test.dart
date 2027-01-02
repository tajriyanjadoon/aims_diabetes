import 'package:aims_diabetes/core/dummy_data/dummy_risk.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/risk_model.dart';
import 'package:aims_diabetes/services/mock_risk_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final fixedClockTime = DateTime.now().subtract(const Duration(hours: 2));

  Map<String, String> lowAnswerSet() => const {
        'q1_age': 'age_under_40', // 0
        'q2_sex': 'sex_woman', // 0
        'q3_gestational': 'gestational_no', // 0
        'q4_family_history': 'family_no', // 0
        'q5_high_bp': 'bp_no', // 0
        'q6_activity': 'active_yes', // 0
        'q7_bmi': 'bmi_healthy', // 0
      };

  Map<String, String> moderateAnswerSet() => const {
        'q1_age': 'age_50_59', // 2
        'q2_sex': 'sex_man', // 1
        'q3_gestational': 'gestational_no', // 0
        'q4_family_history': 'family_yes', // 1
        'q5_high_bp': 'bp_no', // 0
        'q6_activity': 'active_yes', // 0
        'q7_bmi': 'bmi_obese', // 2  -> total = 6 (Moderate)
      };

  Map<String, String> highAnswerSet() => const {
        'q1_age': 'age_60_plus', // 3
        'q2_sex': 'sex_man', // 1
        'q3_gestational': 'gestational_yes', // 1
        'q4_family_history': 'family_yes', // 1
        'q5_high_bp': 'bp_yes', // 1
        'q6_activity': 'active_no', // 1
        'q7_bmi': 'bmi_severely_obese', // 3 -> total = 11 (High)
      };

  group('Risk Models — JSON round-trips & copyWith', () {
    test('RiskOption round-trips JSON and supports copyWith', () {
      const option = RiskOption(
        id: 'age_50_59',
        label: '50 – 59',
        points: 2,
      );

      final roundTripped = RiskOption.fromJson(option.toJson());
      expect(roundTripped.id, option.id);
      expect(roundTripped.label, option.label);
      expect(roundTripped.points, option.points);

      final copied = option.copyWith(points: 3);
      expect(copied.id, option.id);
      expect(copied.label, option.label);
      expect(copied.points, 3);
    });

    test('RiskQuestion round-trips all 7 dummyRiskQuestions and supports copyWith',
        () {
      expect(dummyRiskQuestions, hasLength(7));

      final questions =
          dummyRiskQuestions.map(RiskQuestion.fromJson).toList(growable: false);
      final maxTotal = questions.fold<int>(
        0,
        (sum, q) =>
            sum +
            q.options.map((o) => o.points).reduce((a, b) => a > b ? a : b),
      );
      expect(maxTotal, 11);

      for (final q in questions) {
        final roundTripped = RiskQuestion.fromJson(q.toJson());
        expect(roundTripped.id, q.id);
        expect(roundTripped.factorKey, q.factorKey);
        expect(roundTripped.title, q.title);
        expect(roundTripped.subtitle, q.subtitle);
        expect(roundTripped.options.length, q.options.length);
      }

      final copied = questions.first.copyWith(title: 'Updated age question');
      expect(copied.id, questions.first.id);
      expect(copied.title, 'Updated age question');
      expect(copied.options.length, questions.first.options.length);
    });

    test('RiskFactorScore round-trips JSON and supports copyWith', () {
      const factor = RiskFactorScore(
        factorKey: 'age',
        label: 'Age',
        selectedOptionLabel: '50 – 59',
        points: 2,
      );

      final roundTripped = RiskFactorScore.fromJson(factor.toJson());
      expect(roundTripped.factorKey, 'age');
      expect(roundTripped.label, 'Age');
      expect(roundTripped.selectedOptionLabel, '50 – 59');
      expect(roundTripped.points, 2);

      final copied = factor.copyWith(points: 3, selectedOptionLabel: '60+');
      expect(copied.factorKey, 'age');
      expect(copied.points, 3);
      expect(copied.selectedOptionLabel, '60+');
    });

    test('RiskResult round-trips JSON, handles copyWith, and maps toDashboardSummary',
        () {
      final now = fixedClockTime;
      final initial = RiskResult.fromJson(dummyInitialRiskResultJson(now: now));

      final roundTripped = RiskResult.fromJson(initial.toJson());
      expect(roundTripped.id, initial.id);
      expect(roundTripped.score, 3);
      expect(roundTripped.maxScore, 11);
      expect(roundTripped.riskLevel, RiskLevel.low);
      expect(roundTripped.atRisk, isFalse);
      expect(roundTripped.factors, hasLength(7));
      expect(roundTripped.summary, isNotEmpty);
      expect(roundTripped.recommendations, isNotEmpty);
      expect(
        roundTripped.assessedAt.toUtc().difference(initial.assessedAt.toUtc()).abs(),
        lessThan(const Duration(seconds: 1)),
      );

      final copied = initial.copyWith(
        id: 42,
        score: 6,
        riskLevel: RiskLevel.moderate,
        atRisk: true,
      );
      expect(copied.id, 42);
      expect(copied.score, 6);
      expect(copied.riskLevel, RiskLevel.moderate);
      expect(copied.atRisk, isTrue);

      // 14 days ago -> "updated 2 weeks ago"
      final twoWeeksSummary = initial.toDashboardSummary(now: now);
      expect(twoWeeksSummary.riskLevel, 'Low Risk');
      expect(twoWeeksSummary.assessmentName, 'CDC Risk Test');
      expect(twoWeeksSummary.updatedLabel, 'updated 2 weeks ago');
      expect(twoWeeksSummary.score, 3);
      expect(twoWeeksSummary.maxScore, 11);

      // Assessed at now -> "updated just now"
      final justNowResult = copied.copyWith(assessedAt: now);
      final justNowSummary = justNowResult.toDashboardSummary(now: now);
      expect(justNowSummary.riskLevel, 'Moderate Risk');
      expect(justNowSummary.assessmentName, 'CDC Risk Test');
      expect(justNowSummary.updatedLabel, 'updated just now');
      expect(justNowSummary.score, 6);
      expect(justNowSummary.maxScore, 11);
    });
  });

  group('RiskLevel.classify boundary cases', () {
    test('0 and 4 classify as low', () {
      expect(RiskLevel.classify(0), RiskLevel.low);
      expect(RiskLevel.classify(4), RiskLevel.low);
    });

    test('5 and 7 classify as moderate', () {
      expect(RiskLevel.classify(5), RiskLevel.moderate);
      expect(RiskLevel.classify(7), RiskLevel.moderate);
    });

    test('8 and 11 classify as high', () {
      expect(RiskLevel.classify(8), RiskLevel.high);
      expect(RiskLevel.classify(11), RiskLevel.high);
    });
  });

  group('MockRiskService', () {
    test('getQuestions returns all 7 CDC questions in canonical order', () async {
      final service = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => fixedClockTime,
      );

      final questions = await service.getQuestions();
      expect(questions, hasLength(7));
      expect(
        questions.map((q) => q.factorKey).toList(),
        [
          'age',
          'sex',
          'gestational_diabetes',
          'family_history',
          'high_blood_pressure',
          'physically_active',
          'bmi',
        ],
      );
    });

    test('getLatestResult is seeded relative to now (never future, never fixed date)',
        () async {
      final clockA = DateTime.now().subtract(const Duration(days: 1));
      final clockB = DateTime.now().subtract(const Duration(days: 40));

      final serviceA = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => clockA,
      );
      final serviceB = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => clockB,
      );

      final resultA = await serviceA.getLatestResult();
      final resultB = await serviceB.getLatestResult();

      expect(resultA, isNotNull);
      expect(resultB, isNotNull);
      expect(resultA!.assessedAt.isAfter(clockA), isFalse);
      expect(resultB!.assessedAt.isAfter(clockB), isFalse);
      expect(clockA.difference(resultA.assessedAt).inDays, 14);
      expect(clockB.difference(resultB.assessedAt).inDays, 14);
      expect(resultA.assessedAt, isNot(equals(resultB.assessedAt)));
    });

    test('scoreAnswers computes Low (0/11), Moderate (6/11), and High (11/11) deterministically without persisting',
        () async {
      final service = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => fixedClockTime,
      );

      final beforeLatest = await service.getLatestResult();

      final low = await service.scoreAnswers(lowAnswerSet());
      expect(low.score, 0);
      expect(low.maxScore, 11);
      expect(low.riskLevel, RiskLevel.low);
      expect(low.atRisk, isFalse);
      expect(low.factors, hasLength(7));
      expect(
        low.factors.fold<int>(0, (s, f) => s + f.points),
        low.score,
      );
      expect(low.recommendations, equals(dummyRiskRecommendations['low']));

      final moderate = await service.scoreAnswers(moderateAnswerSet());
      expect(moderate.score, 6);
      expect(moderate.riskLevel, RiskLevel.moderate);
      expect(moderate.atRisk, isTrue);
      expect(moderate.factors, hasLength(7));
      expect(
        moderate.factors.fold<int>(0, (s, f) => s + f.points),
        moderate.score,
      );
      expect(
        moderate.recommendations,
        equals(dummyRiskRecommendations['moderate']),
      );

      final high = await service.scoreAnswers(highAnswerSet());
      expect(high.score, 11);
      expect(high.riskLevel, RiskLevel.high);
      expect(high.atRisk, isTrue);
      expect(high.factors, hasLength(7));
      expect(
        high.factors.fold<int>(0, (s, f) => s + f.points),
        high.score,
      );
      expect(high.recommendations, equals(dummyRiskRecommendations['high']));

      // Preview scoring must NOT overwrite the persisted latest result.
      final afterPreviewLatest = await service.getLatestResult();
      expect(afterPreviewLatest?.id, beforeLatest?.id);
      expect(afterPreviewLatest?.score, beforeLatest?.score);
    });

    test('saveResult persists preview and updates getLatestResult', () async {
      final service = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => fixedClockTime,
      );

      final preview = await service.scoreAnswers(moderateAnswerSet());
      expect(preview.id, 0);

      final saved = await service.saveResult(preview);
      expect(saved.id, greaterThan(0));
      expect(saved.score, 6);
      expect(saved.riskLevel, RiskLevel.moderate);

      final latest = await service.getLatestResult();
      expect(latest?.id, saved.id);
      expect(latest?.score, 6);
      expect(latest?.riskLevel, RiskLevel.moderate);
    });

    test('scoreAnswers throws ApiException(422) when answers are incomplete or invalid',
        () async {
      final service = MockRiskService(
        simulatedDelay: Duration.zero,
        clock: () => fixedClockTime,
      );

      await expectLater(
        service.scoreAnswers({'q1_age': 'age_under_40'}),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );

      final bad = Map<String, String>.of(lowAnswerSet())
        ..['q1_age'] = 'non_existent_option';
      await expectLater(
        service.scoreAnswers(bad),
        throwsA(
          isA<ApiException>().having((e) => e.statusCode, 'statusCode', 422),
        ),
      );
    });

    test('simulateError throws ApiException with custom message across all operations',
        () async {
      const customMessage = 'Simulated risk service outage';
      final service = MockRiskService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: customMessage,
        clock: () => fixedClockTime,
      );

      final matcher = throwsA(
        isA<ApiException>()
            .having((e) => e.message, 'message', customMessage)
            .having((e) => e.statusCode, 'statusCode', 500),
      );

      await expectLater(service.getQuestions(), matcher);
      await expectLater(service.getLatestResult(), matcher);
      await expectLater(service.scoreAnswers(lowAnswerSet()), matcher);
      await expectLater(
        service.saveResult(
          RiskResult.fromJson(dummyInitialRiskResultJson(now: fixedClockTime)),
        ),
        matcher,
      );
    });
  });
}
