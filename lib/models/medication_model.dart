/// Immutable data models for the AIMS-Diabetes Medication Tracking module.
///
/// Aligned with Figma `10 · Medication` (node `52:239`) and
/// `21 · Add Medication` (node `59:459`).
///
/// Medication tracking models scheduled regimens, per-day dose instances, and
/// plain taken/total adherence counts — no medical or dosing advice logic.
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

/// Nullable variant of [_parseServerTime] for optional timestamps like `taken_at`.
DateTime? _parseNullableServerTime(dynamic value) {
  if (value == null) return null;
  final raw = value.toString().trim();
  if (raw.isEmpty) return null;
  return _parseServerTime(raw);
}

/// Safely converts a JSON numeric value (`int`, `double`, or numeric `String`) to `int`.
int? _asInt(dynamic value) {
  if (value == null) return null;
  if (value is num) return value.toInt();
  return int.tryParse(value.toString());
}

/// A medication regimen scheduled by the user (e.g. Metformin 500 mg, Twice daily).
class Medication {
  const Medication({
    required this.id,
    required this.userId,
    required this.name,
    required this.dosage,
    required this.form,
    required this.frequency,
    required this.times,
    this.remindersEnabled = true,
    this.notes,
  });

  /// Unique medication regimen identifier.
  final int id;

  /// Owner identifier (set by server from JWT or mock user).
  final String userId;

  /// Medication display name (e.g. `Metformin`, `Vitamin D`).
  final String name;

  /// Strength / dosage label (e.g. `500 mg`, `1000 IU`).
  final String dosage;

  /// Dosage form (e.g. `Tablet`, `Capsule`, `Injection`).
  final String form;

  /// Schedule frequency label (`Once daily`, `Twice daily`, `3× daily`).
  final String frequency;

  /// Scheduled local 24-hour times in `HH:mm` format (e.g. `['08:00', '20:00']`).
  final List<String> times;

  /// Whether reminders are enabled for this medication's scheduled doses.
  final bool remindersEnabled;

  /// Optional plain note (e.g. `With meals`).
  final String? notes;

  Medication copyWith({
    int? id,
    String? userId,
    String? name,
    String? dosage,
    String? form,
    String? frequency,
    List<String>? times,
    bool? remindersEnabled,
    String? notes,
    bool clearNotes = false,
  }) {
    return Medication(
      id: id ?? this.id,
      userId: userId ?? this.userId,
      name: name ?? this.name,
      dosage: dosage ?? this.dosage,
      form: form ?? this.form,
      frequency: frequency ?? this.frequency,
      times: times != null ? List<String>.unmodifiable(times) : this.times,
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  factory Medication.fromJson(Map<String, dynamic> json) {
    final rawTimes = json['times'];
    final parsedTimes = rawTimes is List
        ? rawTimes.map((t) => t.toString()).toList(growable: false)
        : const <String>[];

    return Medication(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] as String?) ?? '',
      dosage: (json['dosage'] as String?) ?? '',
      form: (json['form'] as String?) ?? 'Tablet',
      frequency: (json['frequency'] as String?) ?? 'Once daily',
      times: parsedTimes,
      remindersEnabled: (json['reminders_enabled'] as bool?) ?? true,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'user_id': userId,
        'name': name,
        'dosage': dosage,
        'form': form,
        'frequency': frequency,
        'times': times,
        'reminders_enabled': remindersEnabled,
        if (notes != null) 'notes': notes,
      };
}

/// A single scheduled dose instance for a [Medication] on a specific day/time.
class MedicationDose {
  const MedicationDose({
    required this.id,
    required this.medicationId,
    required this.medicationName,
    required this.dosage,
    required this.scheduledAt,
    this.isTaken = false,
    this.takenAt,
    this.remindersEnabled = true,
    this.notes,
  });

  /// Unique dose instance identifier.
  final int id;

  /// Parent [Medication.id] that generated this dose.
  final int medicationId;

  /// Display name of the parent medication (e.g. `Metformin`).
  final String medicationName;

  /// Strength / dosage label (e.g. `500 mg`).
  final String dosage;

  /// Local timestamp when this dose is scheduled.
  final DateTime scheduledAt;

  /// Whether this dose has been marked taken.
  final bool isTaken;

  /// Local timestamp when this dose was marked taken, or `null` if pending.
  final DateTime? takenAt;

  /// Mirrors the parent medication's reminder toggle for Dashboard reminders.
  final bool remindersEnabled;

  /// Optional plain note copied from the parent medication.
  final String? notes;

  MedicationDose copyWith({
    int? id,
    int? medicationId,
    String? medicationName,
    String? dosage,
    DateTime? scheduledAt,
    bool? isTaken,
    DateTime? takenAt,
    bool clearTakenAt = false,
    bool? remindersEnabled,
    String? notes,
    bool clearNotes = false,
  }) {
    return MedicationDose(
      id: id ?? this.id,
      medicationId: medicationId ?? this.medicationId,
      medicationName: medicationName ?? this.medicationName,
      dosage: dosage ?? this.dosage,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      isTaken: isTaken ?? this.isTaken,
      takenAt: clearTakenAt ? null : (takenAt ?? this.takenAt),
      remindersEnabled: remindersEnabled ?? this.remindersEnabled,
      notes: clearNotes ? null : (notes ?? this.notes),
    );
  }

  factory MedicationDose.fromJson(Map<String, dynamic> json) {
    return MedicationDose(
      id: _asInt(json['id']) ?? 0,
      medicationId: _asInt(json['medication_id']) ?? 0,
      medicationName: (json['medication_name'] as String?) ?? '',
      dosage: (json['dosage'] as String?) ?? '',
      scheduledAt: _parseServerTime(json['scheduled_at']),
      isTaken: (json['is_taken'] as bool?) ?? false,
      takenAt: _parseNullableServerTime(json['taken_at']),
      remindersEnabled: (json['reminders_enabled'] as bool?) ?? true,
      notes: json['notes'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'medication_id': medicationId,
        'medication_name': medicationName,
        'dosage': dosage,
        'scheduled_at': scheduledAt.toUtc().toIso8601String(),
        'is_taken': isTaken,
        if (takenAt != null) 'taken_at': takenAt!.toUtc().toIso8601String(),
        'reminders_enabled': remindersEnabled,
        if (notes != null) 'notes': notes,
      };
}

/// Aggregated today and 7-day weekly medication adherence summary.
class MedicationSummary {
  const MedicationSummary({
    required this.todayTaken,
    required this.todayTotal,
    required this.weeklyTaken,
    required this.weeklyTotal,
  });

  /// Zeroed summary returned when no medication doses exist.
  const MedicationSummary.empty()
      : todayTaken = 0,
        todayTotal = 0,
        weeklyTaken = 0,
        weeklyTotal = 0;

  /// Number of today's scheduled doses marked taken.
  final int todayTaken;

  /// Total number of doses scheduled for today.
  final int todayTotal;

  /// Number of scheduled doses marked taken across the 7-day window.
  final int weeklyTaken;

  /// Total number of scheduled doses across the 7-day window.
  final int weeklyTotal;

  /// Normalized progress ratio for today (`0.0`–`1.0`).
  double get todayProgress =>
      todayTotal > 0 ? (todayTaken / todayTotal).clamp(0.0, 1.0) : 0.0;

  /// Normalized progress ratio for the 7-day window (`0.0`–`1.0`).
  double get weeklyProgress =>
      weeklyTotal > 0 ? (weeklyTaken / weeklyTotal).clamp(0.0, 1.0) : 0.0;

  /// Rounded weekly adherence percentage (`0`–`100`).
  int get weeklyAdherencePercent => (weeklyProgress * 100).round();

  factory MedicationSummary.fromJson(Map<String, dynamic> json) {
    return MedicationSummary(
      todayTaken: _asInt(json['today_taken']) ?? 0,
      todayTotal: _asInt(json['today_total']) ?? 0,
      weeklyTaken: _asInt(json['weekly_taken']) ?? 0,
      weeklyTotal: _asInt(json['weekly_total']) ?? 0,
    );
  }

  Map<String, dynamic> toJson() => {
        'today_taken': todayTaken,
        'today_total': todayTotal,
        'weekly_taken': weeklyTaken,
        'weekly_total': weeklyTotal,
      };
}
