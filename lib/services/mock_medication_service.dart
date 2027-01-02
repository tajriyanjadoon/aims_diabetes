import '../core/dummy_data/dummy_medication.dart';
import '../core/network/api_exception.dart';
import '../models/medication_model.dart';
import 'medication_service.dart';

/// Offline in-memory implementation of [MedicationService] for local
/// development and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Initializes from [dummyMedicationsJson] and [dummyMedicationDosesJson]
///   via `fromJson` unless [initialMedications] / [initialDoses] are supplied.
/// - Shifts seeded dose dates relative to [clock] (`DateTime.now` default) so
///   "Today" (`2/3`) and the 7-day weekly window (`11/12`, `92%`) stay
///   accurate on any calendar date.
/// - Dynamically computes [MedicationSummary] from the in-memory dose store.
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockMedicationService implements MedicationService {
  MockMedicationService({
    List<Medication>? initialMedications,
    List<MedicationDose>? initialDoses,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load medication data. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _medications = initialMedications != null
            ? List<Medication>.of(initialMedications)
            : dummyMedicationsJson.map(Medication.fromJson).toList(),
        _doses = initialDoses != null
            ? List<MedicationDose>.of(initialDoses)
            : _seedRelativeDoses((clock ?? DateTime.now)().toLocal()) {
    _nextMedicationId = _medications.isEmpty
        ? 1
        : _medications.map((m) => m.id).reduce((a, b) => a > b ? a : b) + 1;
    _nextDoseId = _doses.isEmpty
        ? 1
        : _doses.map((d) => d.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<Medication> _medications;
  final List<MedicationDose> _doses;
  late int _nextMedicationId;
  late int _nextDoseId;

  /// Parses [dummyMedicationDosesJson] via [MedicationDose.fromJson] and shifts
  /// each dose's date relative to [now]'s local calendar day so today's doses
  /// and the 7-day weekly adherence window always match on any date.
  static List<MedicationDose> _seedRelativeDoses(DateTime now) {
    final parsed = dummyMedicationDosesJson
        .map(MedicationDose.fromJson)
        .toList();
    if (parsed.isEmpty) return parsed;

    final anchorUtc = parsed
        .map((d) => d.scheduledAt.toUtc())
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final anchorDay =
        DateTime.utc(anchorUtc.year, anchorUtc.month, anchorUtc.day);
    final todayLocal = DateTime(now.year, now.month, now.day);

    return parsed.map((dose) {
      final schedUtc = dose.scheduledAt.toUtc();
      final schedDay =
          DateTime.utc(schedUtc.year, schedUtc.month, schedUtc.day);
      final dayDelta = anchorDay.difference(schedDay).inDays;
      final shiftedDay = todayLocal.subtract(Duration(days: dayDelta));

      final shiftedScheduledAt = DateTime(
        shiftedDay.year,
        shiftedDay.month,
        shiftedDay.day,
        schedUtc.hour,
        schedUtc.minute,
        schedUtc.second,
      );

      DateTime? shiftedTakenAt;
      if (dose.takenAt != null) {
        final takenUtc = dose.takenAt!.toUtc();
        final candidateTakenAt = DateTime(
          shiftedDay.year,
          shiftedDay.month,
          shiftedDay.day,
          takenUtc.hour,
          takenUtc.minute,
          takenUtc.second,
        );
        shiftedTakenAt =
            candidateTakenAt.isAfter(now) ? now : candidateTakenAt;
      }

      return dose.copyWith(
        scheduledAt: shiftedScheduledAt,
        takenAt: shiftedTakenAt,
        clearTakenAt: shiftedTakenAt == null,
      );
    }).toList();
  }

  /// Parses a time label like `'08:00'`, `'20:30'`, `'8:00 AM'`, or `'8:00 PM'`
  /// into `(hour, minute)` in 24-hour time. Falls back to `(8, 0)` if invalid.
  static ({int hour, int minute}) _parseTimeLabel(String raw) {
    final trimmed = raw.trim().toUpperCase();
    final match = RegExp(r'^(\d{1,2}):(\d{2})(?:\s*(AM|PM))?$')
        .firstMatch(trimmed);
    if (match == null) return (hour: 8, minute: 0);

    var hour = int.tryParse(match.group(1)!) ?? 8;
    final minute = (int.tryParse(match.group(2)!) ?? 0).clamp(0, 59);
    final period = match.group(3);

    if (period == 'AM') {
      if (hour == 12) hour = 0;
    } else if (period == 'PM') {
      if (hour < 12) hour += 12;
    }

    return (hour: hour.clamp(0, 23), minute: minute);
  }

  Future<void> _delayAndCheckError() async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }
    if (simulateError) {
      throw ApiException(simulatedErrorMessage, statusCode: 500);
    }
  }

  DateTime _dateOnly(DateTime dt) {
    final local = dt.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  @override
  Future<List<Medication>> getMedications() async {
    await _delayAndCheckError();
    return List<Medication>.unmodifiable(_medications);
  }

  @override
  Future<List<MedicationDose>> getTodayDoses() async {
    await _delayAndCheckError();
    final today = (_clock ?? DateTime.now)().toLocal();
    final todayDoses = _doses
        .where((dose) => _isSameLocalDay(dose.scheduledAt, today))
        .toList()
      ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return List<MedicationDose>.unmodifiable(todayDoses);
  }

  @override
  Future<List<MedicationDose>> getRecentDoses() async {
    await _delayAndCheckError();
    final sorted = List<MedicationDose>.of(_doses)
      ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));
    return List<MedicationDose>.unmodifiable(sorted);
  }

  @override
  Future<MedicationDose> toggleDoseTaken(int doseId) async {
    await _delayAndCheckError();
    final index = _doses.indexWhere((d) => d.id == doseId);
    if (index == -1) {
      throw ApiException('Dose not found.', statusCode: 404);
    }

    final current = _doses[index];
    final now = (_clock ?? DateTime.now)().toLocal();
    final nextTaken = !current.isTaken;
    final updated = current.copyWith(
      isTaken: nextTaken,
      takenAt: nextTaken ? now : null,
      clearTakenAt: !nextTaken,
    );
    _doses[index] = updated;
    return updated;
  }

  @override
  Future<void> deleteDose(int medicationId, int doseId) async {
    await _delayAndCheckError();
    final index = _doses.indexWhere(
      (d) => d.id == doseId && d.medicationId == medicationId,
    );
    if (index == -1) {
      throw ApiException('Medication dose not found.', statusCode: 404);
    }
    _doses[index] = _doses[index].copyWith(
      isTaken: false,
      clearTakenAt: true,
    );
  }

  @override
  Future<Medication> addMedication({
    required String name,
    required String dosage,
    required String form,
    required String frequency,
    required List<String> times,
    bool remindersEnabled = true,
    String? notes,
  }) async {
    await _delayAndCheckError();

    final trimmedName = name.trim();
    final trimmedDosage = dosage.trim();
    final trimmedForm = form.trim();
    final trimmedNotes = notes?.trim();
    final cleanTimes = times
        .map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);

    final medication = Medication(
      id: _nextMedicationId++,
      userId: 'mock_user_1',
      name: trimmedName,
      dosage: trimmedDosage,
      form: trimmedForm.isEmpty ? 'Tablet' : trimmedForm,
      frequency: frequency,
      times: cleanTimes,
      remindersEnabled: remindersEnabled,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
    );
    _medications.add(medication);

    // Generate today's untaken scheduled dose entries from the medication times.
    final now = (_clock ?? DateTime.now)().toLocal();
    for (final timeLabel in cleanTimes) {
      final parsed = _parseTimeLabel(timeLabel);
      _doses.add(
        MedicationDose(
          id: _nextDoseId++,
          medicationId: medication.id,
          medicationName: medication.name,
          dosage: medication.dosage,
          scheduledAt: DateTime(
            now.year,
            now.month,
            now.day,
            parsed.hour,
            parsed.minute,
          ),
          isTaken: false,
          takenAt: null,
          remindersEnabled: medication.remindersEnabled,
          notes: medication.notes,
        ),
      );
    }

    return medication;
  }

  @override
  Future<Medication> updateMedication(
    int id, {
    String? name,
    String? dosage,
    String? form,
    String? frequency,
    List<String>? times,
    bool? remindersEnabled,
    String? notes,
  }) async {
    await _delayAndCheckError();
    final index = _medications.indexWhere((m) => m.id == id);
    if (index == -1) {
      throw ApiException('Medication not found.', statusCode: 404);
    }

    final current = _medications[index];
    final cleanTimes = times
        ?.map((t) => t.trim())
        .where((t) => t.isNotEmpty)
        .toList(growable: false);
    final trimmedForm = form?.trim();
    final trimmedNotes = notes?.trim();

    final updated = current.copyWith(
      name: name != null ? name.trim() : current.name,
      dosage: dosage != null ? dosage.trim() : current.dosage,
      form: (trimmedForm != null && trimmedForm.isNotEmpty)
          ? trimmedForm
          : current.form,
      frequency: frequency ?? current.frequency,
      times: cleanTimes ?? current.times,
      remindersEnabled: remindersEnabled ?? current.remindersEnabled,
      notes: notes == null
          ? current.notes
          : (trimmedNotes!.isEmpty ? null : trimmedNotes),
      clearNotes: notes != null && trimmedNotes!.isEmpty,
    );
    _medications[index] = updated;

    // Preserve historical doses while syncing name/dosage and today's untaken slots.
    final now = (_clock ?? DateTime.now)().toLocal();
    for (var i = 0; i < _doses.length; i++) {
      final dose = _doses[i];
      if (dose.medicationId != id) continue;
      _doses[i] = dose.copyWith(
        medicationName: updated.name,
        dosage: updated.dosage,
        remindersEnabled: updated.remindersEnabled,
        notes: updated.notes,
        clearNotes: updated.notes == null,
      );
    }

    if (cleanTimes != null) {
      _doses.removeWhere(
        (d) =>
            d.medicationId == id &&
            !d.isTaken &&
            _isSameLocalDay(d.scheduledAt, now),
      );
      final takenTodayTimes = _doses
          .where(
            (d) =>
                d.medicationId == id &&
                d.isTaken &&
                _isSameLocalDay(d.scheduledAt, now),
          )
          .map(
            (d) =>
                '${d.scheduledAt.hour.toString().padLeft(2, '0')}:'
                '${d.scheduledAt.minute.toString().padLeft(2, '0')}',
          )
          .toSet();

      for (final timeLabel in cleanTimes) {
        final parsed = _parseTimeLabel(timeLabel);
        final key = '${parsed.hour.toString().padLeft(2, '0')}:'
            '${parsed.minute.toString().padLeft(2, '0')}';
        if (takenTodayTimes.contains(key)) continue;
        _doses.add(
          MedicationDose(
            id: _nextDoseId++,
            medicationId: updated.id,
            medicationName: updated.name,
            dosage: updated.dosage,
            scheduledAt: DateTime(
              now.year,
              now.month,
              now.day,
              parsed.hour,
              parsed.minute,
            ),
            isTaken: false,
            takenAt: null,
            remindersEnabled: updated.remindersEnabled,
            notes: updated.notes,
          ),
        );
      }
    }

    return updated;
  }

  @override
  Future<void> deleteMedication(int id) async {
    await _delayAndCheckError();
    _medications.removeWhere((m) => m.id == id);
    _doses.removeWhere((d) => d.medicationId == id);
  }

  @override
  Future<MedicationSummary> getSummary() async {
    await _delayAndCheckError();

    if (_doses.isEmpty) {
      return const MedicationSummary.empty();
    }

    final now = (_clock ?? DateTime.now)().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final startDay = today.subtract(const Duration(days: 6));

    var todayTaken = 0;
    var todayTotal = 0;
    var weeklyTaken = 0;
    var weeklyTotal = 0;

    for (final dose in _doses) {
      final day = _dateOnly(dose.scheduledAt);

      if (day == today) {
        todayTotal++;
        if (dose.isTaken) todayTaken++;
      }

      if (!day.isBefore(startDay) && !day.isAfter(today)) {
        weeklyTotal++;
        if (dose.isTaken) weeklyTaken++;
      }
    }

    return MedicationSummary(
      todayTaken: todayTaken,
      todayTotal: todayTotal,
      weeklyTaken: weeklyTaken,
      weeklyTotal: weeklyTotal,
    );
  }
}
