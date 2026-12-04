import '../core/dummy_data/dummy_risk.dart';
import '../core/network/api_exception.dart';
import '../models/risk_model.dart';
import 'risk_service.dart';

/// Offline in-memory implementation of [RiskService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Seeds the initial latest result from [dummyInitialRiskResultJson] relative
///   to [clock] (default `DateTime.now`), never a fixed calendar date.
/// - Supports deterministic preview scoring via [scoreAnswers] and explicit
///   persistence via [saveResult].
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading and error states.
class MockRiskService implements RiskService {
  MockRiskService({
    RiskResult? initialResult,
    bool seedInitialResult = true,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to process risk assessment. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _questions = dummyRiskQuestions
            .map(RiskQuestion.fromJson)
            .toList(growable: false),
        _latestResult = initialResult ??
            (seedInitialResult
                ? RiskResult.fromJson(
                    dummyInitialRiskResultJson(
                      now: (clock ?? DateTime.now)().toLocal(),
                    ),
                  )
                : null) {
    _nextId = (_latestResult?.id ?? 0) + 1;
  }

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<RiskQuestion> _questions;
  RiskResult? _latestResult;
  late int _nextId;

  DateTime _now() => (_clock ?? DateTime.now)().toLocal();

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  @override
  Future<List<RiskQuestion>> getQuestions() async {
    await _delayAndCheckError();
    return List<RiskQuestion>.unmodifiable(_questions);
  }

  @override
  Future<RiskResult?> getLatestResult() async {
    await _delayAndCheckError();
    return _latestResult;
  }

  @override
  Future<RiskResult> scoreAnswers(
    Map<String, String> answersByQuestionId,
  ) async {
    await _delayAndCheckError();

    var totalScore = 0;
    final factors = <RiskFactorScore>[];

    for (final question in _questions) {
      final selectedOptionId = answersByQuestionId[question.id];
      if (selectedOptionId == null) {
        throw ApiException(
          'Missing answer for "${question.title}".',
          statusCode: 422,
        );
      }

      RiskOption? selectedOption;
      for (final option in question.options) {
        if (option.id == selectedOptionId) {
          selectedOption = option;
          break;
        }
      }

      if (selectedOption == null) {
        throw ApiException(
          'Invalid option "$selectedOptionId" for "${question.title}".',
          statusCode: 422,
        );
      }

      totalScore += selectedOption.points;
      factors.add(
        RiskFactorScore(
          factorKey: question.factorKey,
          label: dummyRiskFactorLabels[question.factorKey] ?? question.title,
          selectedOptionLabel: selectedOption.label,
          points: selectedOption.points,
        ),
      );
    }

    final level = RiskLevel.classify(totalScore);
    final summary = dummyRiskSummaries[level.key] ?? '';
    final recommendations = List<String>.unmodifiable(
      dummyRiskRecommendations[level.key] ?? const <String>[],
    );

    return RiskResult(
      id: 0,
      score: totalScore,
      maxScore: RiskResult.defaultMaxScore,
      riskLevel: level,
      atRisk: totalScore >= RiskResult.atRiskThreshold,
      factors: List<RiskFactorScore>.unmodifiable(factors),
      summary: summary,
      recommendations: recommendations,
      assessedAt: _now(),
    );
  }

  @override
  Future<RiskResult> saveResult(RiskResult result) async {
    await _delayAndCheckError();

    final persisted = result.id <= 0
        ? result.copyWith(id: _nextId++)
        : result;
    if (persisted.id >= _nextId) {
      _nextId = persisted.id + 1;
    }
    _latestResult = persisted;
    return persisted;
  }
}
