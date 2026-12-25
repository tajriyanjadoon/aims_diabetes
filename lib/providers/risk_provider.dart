import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/risk_model.dart';
import '../services/mock_risk_service.dart';
import '../services/risk_service.dart';

/// State management provider for the Prediabetes Risk Assessment module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages the 7-question CDC questionnaire draft, preview scoring ([submit]),
/// explicit persistence ([saveResult]), and the latest saved [RiskResult].
/// Defaults to [MockRiskService] unless a custom [RiskService] is injected.
class RiskProvider extends ChangeNotifier {
  RiskProvider([RiskService? service])
      : _service = service ?? MockRiskService();

  final RiskService _service;

  List<RiskQuestion> _questions = const [];
  int _currentStepIndex = 0;
  final Map<String, String> _answers = <String, String>{};
  RiskResult? _draftResult;
  RiskResult? _latestResult;
  bool _isLoading = false;
  bool _isSubmitting = false;
  bool _hasLoaded = false;
  String? _errorMessage;

  // ── Public State Getters ──────────────────────────────────────────────────

  /// Unmodifiable list of CDC assessment questions in canonical order.
  List<RiskQuestion> get questions => List<RiskQuestion>.unmodifiable(_questions);

  /// Zero-based index of the active questionnaire step (`0..questions.length-1`).
  int get currentStepIndex => _currentStepIndex;

  /// Unmodifiable map of selected answers (`questionId` → `optionId`).
  Map<String, String> get answers => Map<String, String>.unmodifiable(_answers);

  /// Latest scored preview result from [submit] (not persisted until [saveResult]).
  RiskResult? get draftResult => _draftResult;

  /// Most recently persisted assessment result shown on the Home RiskCard.
  RiskResult? get latestResult => _latestResult;

  /// True while questions and the latest saved result are being loaded.
  bool get isLoading => _isLoading;

  /// True while [submit] or [saveResult] is in flight.
  bool get isSubmitting => _isSubmitting;

  /// True once [loadInitial] has completed successfully at least once.
  bool get hasLoaded => _hasLoaded;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  // ── Derived Getters ───────────────────────────────────────────────────────

  /// The question currently displayed at [currentStepIndex], or `null` if none.
  RiskQuestion? get currentQuestion {
    if (_questions.isEmpty ||
        _currentStepIndex < 0 ||
        _currentStepIndex >= _questions.length) {
      return null;
    }
    return _questions[_currentStepIndex];
  }

  /// Selected option ID for [currentQuestion], or `null` if unanswered.
  String? get selectedOptionIdForCurrent {
    final question = currentQuestion;
    if (question == null) return null;
    return _answers[question.id];
  }

  /// True when [currentQuestion] has an option selected.
  bool get canContinue => selectedOptionIdForCurrent != null;

  /// True when [currentStepIndex] is on the final question.
  bool get isLastStep =>
      _questions.isNotEmpty && _currentStepIndex == _questions.length - 1;

  /// Normalized progress ratio (`(currentStepIndex + 1) / questions.length`).
  double get progress {
    if (_questions.isEmpty) return 0.0;
    return ((_currentStepIndex + 1) / _questions.length).clamp(0.0, 1.0);
  }

  /// Running sum of points across all currently selected answers.
  int get currentScore {
    var total = 0;
    for (final question in _questions) {
      final selectedId = _answers[question.id];
      if (selectedId == null) continue;
      for (final option in question.options) {
        if (option.id == selectedId) {
          total += option.points;
          break;
        }
      }
    }
    return total;
  }

  // ── BMI Pre-fill Helper ───────────────────────────────────────────────────

  /// Maps a numeric BMI value to the corresponding Q7 option ID.
  ///
  /// - `< 25.0` → `bmi_healthy` (0 pts)
  /// - `25.0 – < 30.0` → `bmi_overweight` (1 pt)
  /// - `30.0 – < 40.0` → `bmi_obese` (2 pts)
  /// - `>= 40.0` → `bmi_severely_obese` (3 pts)
  static String? bmiOptionIdForValue(double? bmi) {
    if (bmi == null || !bmi.isFinite || bmi <= 0) return null;
    if (bmi < 25.0) return 'bmi_healthy';
    if (bmi < 30.0) return 'bmi_overweight';
    if (bmi < 40.0) return 'bmi_obese';
    return 'bmi_severely_obese';
  }

  void _applyBmiPrefillIfAbsent(double? userBmi) {
    final targetOptionId = bmiOptionIdForValue(userBmi);
    if (targetOptionId == null) return;

    for (final question in _questions) {
      if (question.factorKey != 'bmi') continue;
      if (_answers.containsKey(question.id)) return;
      final hasOption = question.options.any((o) => o.id == targetOptionId);
      if (hasOption) {
        _answers[question.id] = targetOptionId;
      }
      return;
    }
  }

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads the CDC questions and the latest persisted [RiskResult].
  ///
  /// - Guards against duplicate concurrent loads while [isLoading] is `true`.
  /// - Skips redundant fetches once [hasLoaded] is `true` unless [refresh] is `true`.
  /// - When [userBmi] is supplied, pre-selects the matching Q7 BMI bracket if
  ///   Q7 has not yet been answered (remains freely overridable).
  Future<void> loadInitial({
    double? userBmi,
    bool refresh = false,
  }) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) {
      if (userBmi != null) {
        final beforeLen = _answers.length;
        _applyBmiPrefillIfAbsent(userBmi);
        if (_answers.length != beforeLen) {
          notifyListeners();
        }
      }
      return;
    }

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _questions = await _service.getQuestions();
      _latestResult = await _service.getLatestResult();
      _hasLoaded = true;
      _applyBmiPrefillIfAbsent(userBmi);
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Records or overrides the selected [optionId] for [questionId].
  void selectOption(String questionId, String optionId) {
    if (_answers[questionId] == optionId && _errorMessage == null) return;
    _answers[questionId] = optionId;
    _errorMessage = null;
    notifyListeners();
  }

  /// Advances to the next question, clamped to the last step.
  void nextStep() {
    if (_questions.isEmpty || _currentStepIndex >= _questions.length - 1) {
      return;
    }
    _currentStepIndex++;
    notifyListeners();
  }

  /// Moves back to the previous question, clamped to step 0.
  void previousStep() {
    if (_currentStepIndex <= 0) return;
    _currentStepIndex--;
    notifyListeners();
  }

  /// Scores the current [answers] via [RiskService.scoreAnswers] and stores
  /// the preview in [draftResult] without modifying [latestResult].
  ///
  /// Guards against duplicate concurrent submissions while [isSubmitting] is `true`.
  /// Returns `true` on success or `false` on failure.
  Future<bool> submit() async {
    if (_isSubmitting) return false;

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _draftResult = await _service.scoreAnswers(
        Map<String, String>.of(_answers),
      );
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Persists [draftResult] via [RiskService.saveResult] and updates [latestResult].
  ///
  /// Used by the Results screen's `"Save result"` CTA.
  /// Guards against duplicate concurrent calls while [isSubmitting] is `true`.
  /// Returns `true` on success or `false` on failure.
  Future<bool> saveResult() async {
    if (_isSubmitting) return false;
    final preview = _draftResult;
    if (preview == null) {
      _errorMessage = 'No assessment result to save.';
      notifyListeners();
      return false;
    }

    _isSubmitting = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final saved = await _service.saveResult(preview);
      _latestResult = saved;
      _draftResult = saved;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Clears the in-progress answers and [draftResult] and resets to step 0
  /// without touching [latestResult] or loaded [questions].
  void resetDraft({double? userBmi}) {
    _answers.clear();
    _draftResult = null;
    _currentStepIndex = 0;
    _errorMessage = null;
    _applyBmiPrefillIfAbsent(userBmi);
    notifyListeners();
  }

  /// Convenience alias for [resetDraft] used by the Results `"Retake"` CTA.
  void retake({double? userBmi}) => resetDraft(userBmi: userBmi);

  /// Resets all cached risk state (called on logout for shared-device privacy).
  void clear() {
    _questions = const [];
    _currentStepIndex = 0;
    _answers.clear();
    _draftResult = null;
    _latestResult = null;
    _isLoading = false;
    _isSubmitting = false;
    _hasLoaded = false;
    _errorMessage = null;
    notifyListeners();
  }
}
