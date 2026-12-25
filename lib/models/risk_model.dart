/// Immutable data models for the AIMS-Diabetes Prediabetes Risk Assessment module.
///
/// Aligned with the 7-question CDC Prediabetes Risk Test (max 11 points),
/// Figma `03 · Risk Assessment` (`22:63`), and Figma `12 · Risk Results` (`54:212`).
///
/// Safety note: AIMSD is an educational screening and self-management tool.
/// Risk bands (`Low Risk`, `Moderate Risk`, `High Risk`) are informational
/// screening estimates and do not constitute a medical diagnosis.
library;

import 'dashboard_model.dart';

/// Parses a server ISO-8601 timestamp string as UTC and converts to local time.
DateTime _parseServerTime(dynamic value) {
  if (value == null) return DateTime.now();
  final raw = value.toString().trim();
  if (raw.isEmpty) return DateTime.now();

  final hasTimezone = raw.endsWith('Z') ||
      raw.endsWith('z') ||
      RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
  final normalized = hasTimezone ? raw : '${raw}Z';
  return (DateTime.tryParse(normalized) ?? DateTime.now()).toLocal();
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// Risk classification bands for the 0–11 CDC Prediabetes Risk Test.
enum RiskLevel {
  low,
  moderate,
  high;

  /// Full display label used in Hero Result card and Home Dashboard RiskCard.
  String get label => switch (this) {
        RiskLevel.low => 'Low Risk',
        RiskLevel.moderate => 'Moderate Risk',
        RiskLevel.high => 'High Risk',
      };

  /// Short segment label used in the 3-band scale bar.
  String get shortLabel => switch (this) {
        RiskLevel.low => 'Low',
        RiskLevel.moderate => 'Moderate',
        RiskLevel.high => 'High',
      };

  /// Canonical JSON key.
  String get key => name;

  /// Pure deterministic band classifier:
  /// - `0–4` → [RiskLevel.low]
  /// - `5–7` → [RiskLevel.moderate]
  /// - `8–11` (and above) → [RiskLevel.high]
  static RiskLevel classify(int score) {
    if (score <= 4) return RiskLevel.low;
    if (score <= 7) return RiskLevel.moderate;
    return RiskLevel.high;
  }

  /// Parses a JSON string (`'low'`, `'Low Risk'`, `'moderate'`, `'high'`, etc.).
  static RiskLevel fromJson(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (normalized.contains('high')) return RiskLevel.high;
    if (normalized.contains('moderate') || normalized.contains('medium')) {
      return RiskLevel.moderate;
    }
    return RiskLevel.low;
  }
}

/// A single selectable answer option for a [RiskQuestion].
class RiskOption {
  const RiskOption({
    required this.id,
    required this.label,
    required this.points,
  });

  final String id;
  final String label;
  final int points;

  factory RiskOption.fromJson(Map<String, dynamic> json) {
    return RiskOption(
      id: (json['id'] ?? '').toString(),
      label: (json['label'] as String?) ?? '',
      points: _asInt(json['points']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'label': label,
        'points': points,
      };

  RiskOption copyWith({
    String? id,
    String? label,
    int? points,
  }) {
    return RiskOption(
      id: id ?? this.id,
      label: label ?? this.label,
      points: points ?? this.points,
    );
  }
}

/// One question in the 7-step CDC Prediabetes Risk Test.
class RiskQuestion {
  const RiskQuestion({
    required this.id,
    required this.factorKey,
    required this.title,
    required this.subtitle,
    required this.options,
  });

  final String id;
  final String factorKey;
  final String title;
  final String subtitle;
  final List<RiskOption> options;

  factory RiskQuestion.fromJson(Map<String, dynamic> json) {
    final rawOptions = json['options'];
    final parsedOptions = rawOptions is List
        ? rawOptions
            .whereType<Map<String, dynamic>>()
            .map(RiskOption.fromJson)
            .toList(growable: false)
        : const <RiskOption>[];

    return RiskQuestion(
      id: (json['id'] ?? '').toString(),
      factorKey: (json['factor_key'] as String?) ?? '',
      title: (json['title'] as String?) ?? '',
      subtitle: (json['subtitle'] as String?) ?? '',
      options: parsedOptions,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'factor_key': factorKey,
        'title': title,
        'subtitle': subtitle,
        'options': options.map((o) => o.toJson()).toList(growable: false),
      };

  RiskQuestion copyWith({
    String? id,
    String? factorKey,
    String? title,
    String? subtitle,
    List<RiskOption>? options,
  }) {
    return RiskQuestion(
      id: id ?? this.id,
      factorKey: factorKey ?? this.factorKey,
      title: title ?? this.title,
      subtitle: subtitle ?? this.subtitle,
      options: options ?? this.options,
    );
  }
}

/// Per-question contribution row shown in the Results "Score breakdown" card.
class RiskFactorScore {
  const RiskFactorScore({
    required this.factorKey,
    required this.label,
    required this.selectedOptionLabel,
    required this.points,
  });

  final String factorKey;
  final String label;
  final String selectedOptionLabel;
  final int points;

  factory RiskFactorScore.fromJson(Map<String, dynamic> json) {
    return RiskFactorScore(
      factorKey: (json['factor_key'] as String?) ?? '',
      label: (json['label'] as String?) ?? '',
      selectedOptionLabel: (json['selected_option_label'] as String?) ?? '',
      points: _asInt(json['points']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'factor_key': factorKey,
        'label': label,
        'selected_option_label': selectedOptionLabel,
        'points': points,
      };

  RiskFactorScore copyWith({
    String? factorKey,
    String? label,
    String? selectedOptionLabel,
    int? points,
  }) {
    return RiskFactorScore(
      factorKey: factorKey ?? this.factorKey,
      label: label ?? this.label,
      selectedOptionLabel: selectedOptionLabel ?? this.selectedOptionLabel,
      points: points ?? this.points,
    );
  }
}

/// Completed (or preview) CDC Prediabetes Risk Test result.
class RiskResult {
  const RiskResult({
    required this.id,
    required this.score,
    this.maxScore = defaultMaxScore,
    required this.riskLevel,
    required this.atRisk,
    required this.factors,
    required this.summary,
    required this.recommendations,
    required this.assessedAt,
  });

  static const int defaultMaxScore = 11;
  static const int atRiskThreshold = 5;
  static const String defaultAssessmentName = 'CDC Risk Test';

  final int id;
  final int score;
  final int maxScore;
  final RiskLevel riskLevel;
  final bool atRisk;
  final List<RiskFactorScore> factors;
  final String summary;
  final List<String> recommendations;
  final DateTime assessedAt;

  factory RiskResult.fromJson(Map<String, dynamic> json) {
    final score = _asInt(json['score']) ?? 0;
    final rawLevel = json['risk_level'] as String?;
    final riskLevel = (rawLevel != null && rawLevel.trim().isNotEmpty)
        ? RiskLevel.fromJson(rawLevel)
        : RiskLevel.classify(score);
    final rawFactors = json['factors'];
    final factors = rawFactors is List
        ? rawFactors
            .whereType<Map<String, dynamic>>()
            .map(RiskFactorScore.fromJson)
            .toList(growable: false)
        : const <RiskFactorScore>[];
    final rawRecs = json['recommendations'];
    final recommendations = rawRecs is List
        ? rawRecs.map((e) => e.toString()).toList(growable: false)
        : const <String>[];

    return RiskResult(
      id: _asInt(json['id']) ?? 0,
      score: score,
      maxScore: _asInt(json['max_score']) ?? defaultMaxScore,
      riskLevel: riskLevel,
      atRisk: (json['at_risk'] as bool?) ?? (score >= atRiskThreshold),
      factors: factors,
      summary: (json['summary'] as String?) ?? '',
      recommendations: recommendations,
      assessedAt: _parseServerTime(json['assessed_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'score': score,
        'max_score': maxScore,
        'risk_level': riskLevel.key,
        'at_risk': atRisk,
        'factors': factors.map((f) => f.toJson()).toList(growable: false),
        'summary': summary,
        'recommendations': recommendations,
        'assessed_at': assessedAt.toUtc().toIso8601String(),
      };

  RiskResult copyWith({
    int? id,
    int? score,
    int? maxScore,
    RiskLevel? riskLevel,
    bool? atRisk,
    List<RiskFactorScore>? factors,
    String? summary,
    List<String>? recommendations,
    DateTime? assessedAt,
  }) {
    return RiskResult(
      id: id ?? this.id,
      score: score ?? this.score,
      maxScore: maxScore ?? this.maxScore,
      riskLevel: riskLevel ?? this.riskLevel,
      atRisk: atRisk ?? this.atRisk,
      factors: factors ?? this.factors,
      summary: summary ?? this.summary,
      recommendations: recommendations ?? this.recommendations,
      assessedAt: assessedAt ?? this.assessedAt,
    );
  }

  /// Maps this result to a [DashboardRiskSummary] for the Home Dashboard
  /// `RiskCard`, formatting a relative recency label against [now].
  DashboardRiskSummary toDashboardSummary({required DateTime now}) {
    return DashboardRiskSummary(
      riskLevel: riskLevel.label,
      assessmentName: defaultAssessmentName,
      updatedLabel: _formatUpdatedLabel(assessedAt, now),
      score: score,
      maxScore: maxScore,
      assessedAt: assessedAt,
    );
  }

  static String _formatUpdatedLabel(DateTime assessedAt, DateTime now) {
    final diff = now.toLocal().difference(assessedAt.toLocal());
    if (diff.isNegative || diff.inMinutes < 1) {
      return 'updated just now';
    }
    if (diff.inMinutes < 60) {
      final mins = diff.inMinutes;
      return mins == 1 ? 'updated 1 min ago' : 'updated $mins mins ago';
    }
    if (diff.inHours < 24) {
      final hours = diff.inHours;
      return hours == 1 ? 'updated 1 hr ago' : 'updated $hours hrs ago';
    }
    final days = diff.inDays;
    if (days == 1) return 'updated yesterday';
    if (days < 7) return 'updated $days days ago';
    if (days < 30) {
      final weeks = days ~/ 7;
      return weeks == 1 ? 'updated 1 week ago' : 'updated $weeks weeks ago';
    }
    final months = days ~/ 30;
    return months == 1 ? 'updated 1 month ago' : 'updated $months months ago';
  }
}
