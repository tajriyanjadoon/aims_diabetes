/// Immutable data models for the AIMS-Diabetes Vision AI ("Scan Meal") module.
///
/// Aligned with Figma `11 · Vision AI` (`52:323`) and `POST /api/v1/vision/meal-analysis`
/// (Flutter Development Guide Edition 3.0, Appendix A).
///
/// Safety note: Nutrition and glycemic-load estimates are informational AI
/// approximations; users should verify portion sizes before logging.
library;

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

/// Informational glycemic load classification for a scanned meal.
enum GlycemicLoadLevel {
  low,
  moderate,
  high;

  /// Display heading shown in the Vision AI glycemic load banner.
  String get label => switch (this) {
        GlycemicLoadLevel.low => 'Low glycemic load',
        GlycemicLoadLevel.moderate => 'Moderate glycemic load',
        GlycemicLoadLevel.high => 'High glycemic load',
      };

  /// Default explanatory subtitle when no custom note is supplied.
  String get description => switch (this) {
        GlycemicLoadLevel.low => 'Unlikely to spike your glucose sharply',
        GlycemicLoadLevel.moderate =>
          'May cause a moderate post-meal glucose rise',
        GlycemicLoadLevel.high =>
          'Higher glycemic impact — consider portion size and pairing',
      };

  /// Canonical JSON key.
  String get key => name;

  /// Parses a JSON glycemic load string safely.
  static GlycemicLoadLevel fromJson(String? value) {
    final normalized = (value ?? '').trim().toLowerCase();
    if (normalized.contains('high')) return GlycemicLoadLevel.high;
    if (normalized.contains('moderate') || normalized.contains('medium')) {
      return GlycemicLoadLevel.moderate;
    }
    return GlycemicLoadLevel.low;
  }
}

/// Estimated meal identification and nutrition result from Vision AI analysis.
class VisionScanResult {
  const VisionScanResult({
    required this.id,
    required this.foodName,
    required this.confidencePercent,
    required this.calories,
    required this.carbsG,
    required this.proteinG,
    required this.fatG,
    required this.glycemicLoad,
    required this.glycemicNote,
    required this.scannedAt,
  });

  final int id;
  final String foodName;
  final int confidencePercent;
  final int calories;
  final int carbsG;
  final int proteinG;
  final int fatG;
  final GlycemicLoadLevel glycemicLoad;
  final String glycemicNote;
  final DateTime scannedAt;

  factory VisionScanResult.fromJson(Map<String, dynamic> json) {
    final level = GlycemicLoadLevel.fromJson(json['glycemic_load'] as String?);
    final rawNote = (json['glycemic_note'] as String?)?.trim();

    return VisionScanResult(
      id: _asInt(json['id']) ?? 0,
      foodName: (json['food_name'] as String?) ?? '',
      confidencePercent: (_asInt(json['confidence_percent']) ?? 0).clamp(0, 100),
      calories: _asInt(json['calories']) ?? 0,
      carbsG: _asInt(json['carbs_g']) ?? 0,
      proteinG: _asInt(json['protein_g']) ?? 0,
      fatG: _asInt(json['fat_g']) ?? 0,
      glycemicLoad: level,
      glycemicNote:
          (rawNote != null && rawNote.isNotEmpty) ? rawNote : level.description,
      scannedAt: _parseServerTime(json['scanned_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'food_name': foodName,
        'confidence_percent': confidencePercent,
        'calories': calories,
        'carbs_g': carbsG,
        'protein_g': proteinG,
        'fat_g': fatG,
        'glycemic_load': glycemicLoad.key,
        'glycemic_note': glycemicNote,
        'scanned_at': scannedAt.toUtc().toIso8601String(),
      };

  VisionScanResult copyWith({
    int? id,
    String? foodName,
    int? confidencePercent,
    int? calories,
    int? carbsG,
    int? proteinG,
    int? fatG,
    GlycemicLoadLevel? glycemicLoad,
    String? glycemicNote,
    DateTime? scannedAt,
  }) {
    return VisionScanResult(
      id: id ?? this.id,
      foodName: foodName ?? this.foodName,
      confidencePercent: confidencePercent ?? this.confidencePercent,
      calories: calories ?? this.calories,
      carbsG: carbsG ?? this.carbsG,
      proteinG: proteinG ?? this.proteinG,
      fatG: fatG ?? this.fatG,
      glycemicLoad: glycemicLoad ?? this.glycemicLoad,
      glycemicNote: glycemicNote ?? this.glycemicNote,
      scannedAt: scannedAt ?? this.scannedAt,
    );
  }
}
