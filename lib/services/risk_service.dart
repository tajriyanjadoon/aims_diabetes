import '../models/risk_model.dart';

/// Abstract service contract for Prediabetes Risk Assessment operations.
///
/// Providers depend on this interface so the app can run offline with
/// `MockRiskService` today and swap to a live FastAPI implementation later
/// without changing providers or screens.
abstract class RiskService {
  /// Returns the ordered list of CDC Prediabetes Risk Test questions.
  Future<List<RiskQuestion>> getQuestions();

  /// Returns the user's most recently saved risk assessment result, or `null`
  /// if no assessment has been saved yet.
  Future<RiskResult?> getLatestResult();

  /// Computes a [RiskResult] preview from [answersByQuestionId] (`questionId`
  /// → selected `optionId`) without persisting it as the latest result.
  Future<RiskResult> scoreAnswers(Map<String, String> answersByQuestionId);

  /// Persists [result] as the user's latest risk assessment and returns the
  /// stored copy.
  Future<RiskResult> saveResult(RiskResult result);
}
