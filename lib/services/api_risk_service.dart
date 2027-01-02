import '../core/dummy_data/dummy_risk.dart';
import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/risk_model.dart';
import 'risk_service.dart';

/// Live FastAPI implementation of [RiskService] for the 7-question CDC
/// Prediabetes Risk Test.
///
/// Communicates through the authenticated [ApiClient] against:
/// - `POST /risk-assessment/cdc` with `CDCRiskInput` (`save: false` for
///   preview scoring in [scoreAnswers], `save: true` for persistence in
///   [saveResult])
/// - `GET /risk-assessment/history` returning newest-first assessments
///   ([getHistory] and [getLatestResult])
///
/// Biological sex values from the UI (`sex_man`/`Man`/`Male`,
/// `sex_woman`/`Woman`/`Female`) are normalized to the backend's lowercase
/// `Literal` (`"male"` / `"female"`).
class ApiRiskService implements RiskService {
  ApiRiskService(this._apiClient)
      : _questions = dummyRiskQuestions
            .map(RiskQuestion.fromJson)
            .toList(growable: false);

  final ApiClient _apiClient;
  final List<RiskQuestion> _questions;

  Map<String, String>? _lastDraftAnswers;

  /// Normalizes a UI sex option ID or label (`sex_man`, `Man`, `Male`,
  /// `sex_woman`, `Woman`, `Female`) to the backend's lowercase slug
  /// (`"male"` or `"female"`), or `null` if unrecognized.
  static String? sexToApi(String? value) {
    final normalized = value?.trim().toLowerCase();
    if (normalized == null || normalized.isEmpty) return null;
    return switch (normalized) {
      'sex_man' || 'man' || 'male' => 'male',
      'sex_woman' || 'woman' || 'female' => 'female',
      _ => null,
    };
  }

  /// Builds the `CDCRiskInput` JSON body expected by `POST /risk-assessment/cdc`
  /// from the 7-question UI answer map (`questionId` → `optionId`).
  static Map<String, dynamic> buildCdcPayload(
    Map<String, String> answersByQuestionId, {
    required bool save,
  }) {
    final ageOption = answersByQuestionId['q1_age'];
    final age = switch (ageOption) {
      'age_under_40' => 30,
      'age_40_49' => 45,
      'age_50_59' => 55,
      'age_60_plus' => 65,
      _ => throw ApiException(
          'Missing or invalid answer for age range.',
          statusCode: 422,
        ),
    };

    final sex = sexToApi(answersByQuestionId['q2_sex']);
    if (sex == null) {
      throw ApiException(
        'Missing or invalid answer for biological sex.',
        statusCode: 422,
      );
    }

    final gestational = switch (answersByQuestionId['q3_gestational']) {
      'gestational_yes' => true,
      'gestational_no' => false,
      _ => throw ApiException(
          'Missing or invalid answer for gestational diabetes.',
          statusCode: 422,
        ),
    };

    final familyHistory = switch (answersByQuestionId['q4_family_history']) {
      'family_yes' => true,
      'family_no' => false,
      _ => throw ApiException(
          'Missing or invalid answer for family history.',
          statusCode: 422,
        ),
    };

    final highBloodPressure = switch (answersByQuestionId['q5_high_bp']) {
      'bp_yes' => true,
      'bp_no' => false,
      _ => throw ApiException(
          'Missing or invalid answer for high blood pressure.',
          statusCode: 422,
        ),
    };

    final physicallyActive = switch (answersByQuestionId['q6_activity']) {
      'active_yes' => true,
      'active_no' => false,
      _ => throw ApiException(
          'Missing or invalid answer for physical activity.',
          statusCode: 422,
        ),
    };

    final bmi = switch (answersByQuestionId['q7_bmi']) {
      'bmi_healthy' => 22.0,
      'bmi_overweight' => 27.5,
      'bmi_obese' => 34.0,
      'bmi_severely_obese' => 42.0,
      _ => throw ApiException(
          'Missing or invalid answer for BMI category.',
          statusCode: 422,
        ),
    };

    return <String, dynamic>{
      'age': age,
      'sex': sex,
      'gestational_diabetes': gestational,
      'family_history': familyHistory,
      'high_blood_pressure': highBloodPressure,
      'physically_active': physicallyActive,
      'bmi': bmi,
      'asian_american': false,
      'save': save,
    };
  }

  @override
  Future<List<RiskQuestion>> getQuestions() async {
    return List<RiskQuestion>.unmodifiable(_questions);
  }

  /// Fetches the user's saved risk assessment history from
  /// `GET /risk-assessment/history`, ordered newest-first.
  Future<List<RiskResult>> getHistory() async {
    try {
      final response = await _apiClient.get('/risk-assessment/history');
      if (response is! List) {
        throw ApiException(
          'Unexpected response format from risk assessment history endpoint.',
        );
      }

      final items = response.map((entry) {
        if (entry is! Map) {
          throw ApiException(
            'Unexpected item format in risk assessment history response.',
          );
        }
        return _mapRiskResult(entry);
      }).toList()
        ..sort((a, b) => b.assessedAt.compareTo(a.assessedAt));

      return List<RiskResult>.unmodifiable(items);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<RiskResult?> getLatestResult() async {
    final history = await getHistory();
    return history.isEmpty ? null : history.first;
  }

  @override
  Future<RiskResult> scoreAnswers(
    Map<String, String> answersByQuestionId,
  ) async {
    try {
      final payload = buildCdcPayload(answersByQuestionId, save: false);
      _lastDraftAnswers = Map<String, String>.of(answersByQuestionId);

      final response = await _apiClient.post(
        '/risk-assessment/cdc',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from CDC risk assessment endpoint.',
        );
      }

      return _mapRiskResult(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<RiskResult> saveResult(RiskResult result) async {
    try {
      final draft = _lastDraftAnswers;
      final payload = draft != null
          ? buildCdcPayload(draft, save: true)
          : _derivePayloadFromResult(result, save: true);

      final response = await _apiClient.post(
        '/risk-assessment/cdc',
        data: payload,
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from CDC risk assessment endpoint.',
        );
      }

      return _mapRiskResult(response);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Derives a best-effort `CDCRiskInput` from [result.factors] if [saveResult]
  /// is ever called directly without a prior [scoreAnswers] call on this
  /// service instance.
  static Map<String, dynamic> _derivePayloadFromResult(
    RiskResult result, {
    required bool save,
  }) {
    RiskFactorScore? factorFor(String key) {
      for (final f in result.factors) {
        if (f.factorKey == key) return f;
      }
      return null;
    }

    final agePoints = factorFor('age')?.points ?? 0;
    final age = switch (agePoints) {
      <= 0 => 30,
      1 => 45,
      2 => 55,
      _ => 65,
    };

    final sexFactor = factorFor('sex');
    final sex = sexToApi(sexFactor?.selectedOptionLabel) ??
        ((sexFactor?.points ?? 0) > 0 ? 'male' : 'female');

    final gestational = (factorFor('gestational_diabetes')?.points ?? 0) > 0;
    final familyHistory = (factorFor('family_history')?.points ?? 0) > 0;
    final highBp = (factorFor('high_blood_pressure')?.points ?? 0) > 0;
    final physicallyActive = (factorFor('physically_active')?.points ?? 0) == 0;

    final bmiPoints = factorFor('bmi')?.points ?? 0;
    final bmi = switch (bmiPoints) {
      <= 0 => 22.0,
      1 => 27.5,
      2 => 34.0,
      _ => 42.0,
    };

    return <String, dynamic>{
      'age': age,
      'sex': sex,
      'gestational_diabetes': gestational,
      'family_history': familyHistory,
      'high_blood_pressure': highBp,
      'physically_active': physicallyActive,
      'bmi': bmi,
      'asian_american': false,
      'save': save,
    };
  }

  static RiskResult _mapRiskResult(Map<dynamic, dynamic> raw) {
    final json = Map<String, dynamic>.from(raw);
    final score = _asRoundedInt(json['score'] ?? json['risk_score']) ?? 0;
    final maxScore = _asInt(json['max_score']) ?? RiskResult.defaultMaxScore;

    final rawFactors = json['factors'];
    final mappedFactors = <Map<String, dynamic>>[];
    if (rawFactors is List) {
      for (final entry in rawFactors) {
        if (entry is! Map) continue;
        final f = Map<String, dynamic>.from(entry);
        final factorKey =
            (f['key'] ?? f['factor_key'] ?? '').toString().trim();
        final label = dummyRiskFactorLabels[factorKey] ??
            _nonEmptyString(f['label']) ??
            _nonEmptyString(f['question']) ??
            factorKey;
        final selectedOptionLabel = _nonEmptyString(f['answer']) ??
            _nonEmptyString(f['selected_option_label']) ??
            '';
        mappedFactors.add(<String, dynamic>{
          'factor_key': factorKey,
          'label': label,
          'selected_option_label': selectedOptionLabel,
          'points': _asInt(f['points']) ?? 0,
        });
      }
    }

    final rawRecs = json['recommendations'];
    final recommendations = rawRecs is List
        ? rawRecs
            .where((e) => e != null && e.toString().trim().isNotEmpty)
            .map((e) => e.toString())
            .toList(growable: false)
        : const <String>[];

    return RiskResult.fromJson(<String, dynamic>{
      'id': _asInt(json['id']) ?? 0,
      'score': score,
      'max_score': maxScore,
      'risk_level': json['risk_level']?.toString(),
      'at_risk': json['at_risk'] is bool
          ? json['at_risk']
          : (score >= RiskResult.atRiskThreshold),
      'factors': mappedFactors,
      'summary': json['summary']?.toString() ?? '',
      'recommendations': recommendations,
      'assessed_at': json['assessed_at'] ?? json['created_at'],
    });
  }

  static String? _nonEmptyString(dynamic value) {
    if (value == null) return null;
    final trimmed = value.toString().trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static int? _asRoundedInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    if (value is num) return value.round();
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    return int.tryParse(raw) ?? double.tryParse(raw)?.round();
  }
}
