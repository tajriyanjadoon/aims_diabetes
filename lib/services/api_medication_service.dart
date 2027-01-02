import '../core/network/api_client.dart';
import '../core/network/api_exception.dart';
import '../models/medication_model.dart';
import 'medication_service.dart';

/// Structured response snapshot from `GET /medications/today`.
class TodayMedicationSchedule {
  const TodayMedicationSchedule({
    required this.date,
    required this.scheduled,
    required this.taken,
    required this.items,
  });

  final String date;
  final int scheduled;
  final int taken;
  final List<MedicationDose> items;
}

/// Structured response snapshot from `GET /medications/adherence`.
class WeeklyMedicationAdherence {
  const WeeklyMedicationAdherence({
    required this.weekStart,
    required this.weekEnd,
    required this.adherencePercent,
    this.taken,
    this.scheduled,
  });

  final String weekStart;
  final String weekEnd;
  final double? adherencePercent;
  final int? taken;
  final int? scheduled;
}

class _TodayDoseSlot {
  const _TodayDoseSlot({
    required this.medicationId,
    required this.scheduledTime,
    required this.dose,
  });

  final int medicationId;
  final String? scheduledTime;
  final MedicationDose dose;
}

/// Live FastAPI implementation of [MedicationService].
///
/// Communicates through the authenticated [ApiClient] against
/// `/api/v1/medications*`:
/// - `GET /medications?active_only=<bool>` (active regimens ordered by name;
///   `tz_offset` auto-appended by [ApiClient.get])
/// - `GET /medications/{id}`
/// - `POST /medications` (`201 Created`; `times` normalized to `"HH:MM"`)
/// - `PUT /medications/{id}` (partial update)
/// - `DELETE /medications/{id}` (`204 No Content`)
/// - `GET /medications/today?date=YYYY-MM-DD` (returns `{ date, scheduled,
///   taken, items[] }` with `"taken"` | `"skipped"` | `"pending"`)
/// - `POST /medications/{id}/doses` (`201 Created`; lowercase `"taken"` or
///   `"skipped"` status)
/// - `GET /medications/{id}/doses?date=|days=`
/// - `GET /medications/adherence?week=YYYY-MM-DD`
class ApiMedicationService implements MedicationService {
  ApiMedicationService(
    this._apiClient, {
    DateTime Function()? clock,
    int recentDays = defaultRecentDays,
  })  : _clock = clock ?? DateTime.now,
        _recentDays = recentDays < 1 ? 1 : recentDays;

  /// Default lookback window (in days) for [getRecentDoses].
  static const int defaultRecentDays = 7;

  final ApiClient _apiClient;
  final DateTime Function() _clock;
  final int _recentDays;

  final Map<int, Medication> _medicationsById = <int, Medication>{};
  final Map<int, _TodayDoseSlot> _todaySlotsByDoseId = <int, _TodayDoseSlot>{};

  /// Normalizes a dose status to the backend's lowercase contract
  /// (`'taken'` or `'skipped'`).
  static String normalizeDoseStatus(String status) {
    return status.trim().toLowerCase() == 'skipped' ? 'skipped' : 'taken';
  }

  /// Normalizes a clock string (e.g. `'8:00 AM'`, `'8:00'`, `'08:00:00'`,
  /// `'20:30'`) to zero-padded 24-hour `'HH:MM'` format expected by the API.
  static String normalizeTimeTo24Hour(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return '';

    final amPmMatch = RegExp(
      r'^(\d{1,2}):(\d{2})(?::\d{2})?\s*([AaPp][Mm])$',
    ).firstMatch(trimmed);
    if (amPmMatch != null) {
      var hour = int.tryParse(amPmMatch.group(1)!) ?? 0;
      final minute = int.tryParse(amPmMatch.group(2)!) ?? 0;
      final period = amPmMatch.group(3)!.toUpperCase();
      if (period == 'AM') {
        hour = hour == 12 ? 0 : hour;
      } else {
        hour = hour == 12 ? 12 : (hour % 12) + 12;
      }
      return '${hour.clamp(0, 23).toString().padLeft(2, '0')}:'
          '${minute.clamp(0, 59).toString().padLeft(2, '0')}';
    }

    final h24Match = RegExp(r'^(\d{1,2}):(\d{2})(?::\d{2})?$').firstMatch(
      trimmed,
    );
    if (h24Match != null) {
      final hour = int.tryParse(h24Match.group(1)!) ?? 0;
      final minute = int.tryParse(h24Match.group(2)!) ?? 0;
      return '${hour.clamp(0, 23).toString().padLeft(2, '0')}:'
          '${minute.clamp(0, 59).toString().padLeft(2, '0')}';
    }

    return trimmed;
  }

  /// Maps UI frequency labels (`Once daily`, `Twice daily`, `3× daily`) to
  /// backend snake_case slugs (`once_daily`, `twice_daily`, `three_times_daily`).
  static String frequencyToApi(String frequency) {
    final trimmed = frequency.trim();
    if (trimmed.isEmpty) return 'once_daily';
    final normalized = trimmed.toLowerCase().replaceAll('×', 'x');
    return switch (normalized) {
      'once daily' || 'once_daily' || '1x daily' => 'once_daily',
      'twice daily' || 'twice_daily' || '2x daily' => 'twice_daily',
      '3x daily' ||
      'three times daily' ||
      'three_times_daily' =>
        'three_times_daily',
      _ => trimmed,
    };
  }

  /// Maps backend frequency slugs back to UI labels (`Once daily`,
  /// `Twice daily`, `3× daily`), preserving unknown non-empty strings.
  static String frequencyFromApi(String? raw) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return 'Once daily';
    final normalized = trimmed.toLowerCase().replaceAll('×', 'x');
    return switch (normalized) {
      'once_daily' || 'once daily' || '1x daily' => 'Once daily',
      'twice_daily' || 'twice daily' || '2x daily' => 'Twice daily',
      'three_times_daily' ||
      'three times daily' ||
      '3x daily' =>
        '3× daily',
      _ => trimmed,
    };
  }

  @override
  Future<List<Medication>> getMedications({bool activeOnly = true}) async {
    try {
      final response = await _apiClient.get(
        '/medications',
        queryParameters: <String, dynamic>{'active_only': activeOnly},
      );

      if (response is! List) {
        throw ApiException(
          'Unexpected response format from medications list endpoint.',
        );
      }

      final meds = response
          .whereType<Map>()
          .map(_mapMedication)
          .toList(growable: false);

      if (activeOnly) {
        _medicationsById.clear();
      }
      for (final med in meds) {
        _medicationsById[med.id] = med;
      }

      return meds;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Fetches a single medication regimen by [id] (`GET /medications/{id}`).
  Future<Medication> getMedication(int id) async {
    try {
      final response = await _apiClient.get('/medications/$id');
      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from medication detail endpoint.',
        );
      }
      final med = _mapMedication(response);
      _medicationsById[med.id] = med;
      return med;
    } catch (e) {
      throw ApiException.from(e);
    }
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
    DateTime? startDate,
    DateTime? endDate,
    bool active = true,
  }) async {
    try {
      final trimmedDosage = dosage.trim();
      final trimmedForm = form.trim();
      final trimmedNotes = notes?.trim();
      final normalizedTimes = times
          .map(normalizeTimeTo24Hour)
          .where((t) => t.isNotEmpty)
          .toList(growable: false);

      final payload = <String, dynamic>{
        'name': name.trim(),
        if (trimmedDosage.isNotEmpty) 'dosage': trimmedDosage,
        if (trimmedForm.isNotEmpty) 'form': trimmedForm,
        'frequency': frequencyToApi(frequency),
        'times': normalizedTimes,
        if (trimmedNotes != null && trimmedNotes.isNotEmpty)
          'instructions': trimmedNotes,
        'start_date': ?startDate?.toUtc().toIso8601String(),
        'end_date': ?endDate?.toUtc().toIso8601String(),
        'active': active,
      };

      final response = await _apiClient.post('/medications', data: payload);
      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from create medication endpoint.',
        );
      }

      final created = _mapMedication(response);
      _medicationsById[created.id] = created;
      return created;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Partially updates an existing medication (`PUT /medications/{id}`).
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
    String? instructions,
    DateTime? startDate,
    DateTime? endDate,
    bool? active,
  }) async {
    try {
      final resolvedInstructions = instructions ?? notes;
      final payload = <String, dynamic>{
        if (name != null) 'name': name.trim(),
        if (dosage != null) 'dosage': dosage.trim(),
        if (form != null) 'form': form.trim(),
        if (frequency != null) 'frequency': frequencyToApi(frequency),
        if (times != null)
          'times': times
              .map(normalizeTimeTo24Hour)
              .where((t) => t.isNotEmpty)
              .toList(growable: false),
        if (resolvedInstructions != null)
          'instructions': resolvedInstructions.trim(),
        'start_date': ?startDate?.toUtc().toIso8601String(),
        'end_date': ?endDate?.toUtc().toIso8601String(),
        'active': ?active,
      };

      final response = await _apiClient.put('/medications/$id', data: payload);
      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from update medication endpoint.',
        );
      }

      final updated = _mapMedication(response);
      _medicationsById[updated.id] = updated;
      return updated;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<void> deleteMedication(int id) async {
    try {
      await _apiClient.delete('/medications/$id');
      _medicationsById.remove(id);
      _todaySlotsByDoseId.removeWhere((_, slot) => slot.medicationId == id);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Fetches the structured schedule for [date] (defaults to local today) via
  /// `GET /medications/today?date=YYYY-MM-DD`.
  Future<TodayMedicationSchedule> getTodaySchedule({DateTime? date}) async {
    try {
      final targetLocal = (date ?? _clock()).toLocal();
      final dateParam = _formatLocalDate(targetLocal);
      final response = await _apiClient.get(
        '/medications/today',
        queryParameters: <String, dynamic>{'date': dateParam},
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from today medication schedule endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      final resolvedDateStr = (json['date'] as String?)?.trim();
      final scheduleDay = _parseLocalDateOnly(resolvedDateStr, targetLocal);
      final rawItems = json['items'];
      final isCurrentDay =
          date == null || _formatLocalDate(targetLocal) == _formatLocalDate(_clock().toLocal());

      if (isCurrentDay) {
        _todaySlotsByDoseId.clear();
      }

      final items = <MedicationDose>[];
      if (rawItems is List) {
        for (final entry in rawItems) {
          if (entry is! Map) continue;
          final mapped = _mapTodayScheduleItem(entry, scheduleDay);
          items.add(mapped.dose);
          if (isCurrentDay) {
            _todaySlotsByDoseId[mapped.dose.id] = mapped;
          }
        }
      }

      items.sort((a, b) {
        final timeCmp = a.scheduledAt.compareTo(b.scheduledAt);
        if (timeCmp != 0) return timeCmp;
        final medCmp = a.medicationId.compareTo(b.medicationId);
        if (medCmp != 0) return medCmp;
        return a.id.compareTo(b.id);
      });

      final scheduledCount = _asInt(json['scheduled']) ?? items.length;
      final takenCount = _asInt(json['taken']) ??
          items.where((d) => d.isTaken).length;

      return TodayMedicationSchedule(
        date: resolvedDateStr != null && resolvedDateStr.isNotEmpty
            ? resolvedDateStr
            : dateParam,
        scheduled: scheduledCount,
        taken: takenCount,
        items: List<MedicationDose>.unmodifiable(items),
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<MedicationDose>> getTodayDoses() async {
    final schedule = await getTodaySchedule();
    return schedule.items;
  }

  /// Records a taken or skipped dose via `POST /medications/{id}/doses`.
  ///
  /// [status] is normalized to strictly lowercase `'taken'` or `'skipped'`.
  /// Sends `tz_offset` so the server validates future slots and day boundaries
  /// against the user's local calendar day.
  Future<MedicationDose> recordDose(
    int medicationId, {
    String? scheduledTime,
    String status = 'taken',
    DateTime? takenAt,
  }) async {
    try {
      final normalizedStatus = normalizeDoseStatus(status);
      final normalizedTime = scheduledTime != null
          ? normalizeTimeTo24Hour(scheduledTime)
          : null;

      final payload = <String, dynamic>{
        if (normalizedTime != null && normalizedTime.isNotEmpty)
          'scheduled_time': normalizedTime,
        'status': normalizedStatus,
        'taken_at': ?takenAt?.toUtc().toIso8601String(),
      };

      final tzOffset = _clock().timeZoneOffset.inMinutes;
      final response = await _apiClient.post(
        '/medications/$medicationId/doses',
        data: payload,
        queryParameters: <String, dynamic>{'tz_offset': tzOffset},
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from record medication dose endpoint.',
        );
      }

      final mapped = _mapDoseRecord(
        response,
        fallbackMedicationId: medicationId,
        fallbackScheduledTime: normalizedTime,
      );
      _todaySlotsByDoseId[mapped.id] = _TodayDoseSlot(
        medicationId: mapped.medicationId,
        scheduledTime: normalizedTime,
        dose: mapped,
      );
      return mapped;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Deletes a single recorded dose (`DELETE /medications/{id}/doses/{doseId}`)
  /// so its slot returns to pending without affecting the medication regimen.
  @override
  Future<void> deleteDose(int medicationId, int doseId) async {
    try {
      await _apiClient.delete('/medications/$medicationId/doses/$doseId');
      _todaySlotsByDoseId.remove(doseId);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<MedicationDose> toggleDoseTaken(int doseId) async {
    try {
      var slot = _todaySlotsByDoseId[doseId];
      if (slot == null) {
        await getTodaySchedule();
        slot = _todaySlotsByDoseId[doseId];
      }
      if (slot == null) {
        throw ApiException(
          'Medication dose not found.',
          statusCode: 404,
        );
      }

      // Already taken with a real backend dose_id -> untake via DELETE so the
      // slot returns cleanly to pending (never POST status:"skipped").
      if (slot.dose.isTaken && doseId > 0) {
        await deleteDose(slot.medicationId, doseId);
        final syntheticId = _syntheticDoseId(
          slot.medicationId,
          slot.scheduledTime,
        );
        final pendingDose = slot.dose.copyWith(
          id: syntheticId,
          isTaken: false,
          clearTakenAt: true,
        );
        _todaySlotsByDoseId[syntheticId] = _TodayDoseSlot(
          medicationId: slot.medicationId,
          scheduledTime: slot.scheduledTime,
          dose: pendingDose,
        );
        return pendingDose;
      }

      // Pending / not taken (or synthetic negative doseId) -> record taken.
      final recorded = await recordDose(
        slot.medicationId,
        scheduledTime: slot.scheduledTime,
        status: 'taken',
        takenAt: _clock(),
      );

      final enriched = recorded.copyWith(
        medicationName: recorded.medicationName.isNotEmpty
            ? recorded.medicationName
            : slot.dose.medicationName,
        dosage: recorded.dosage.isNotEmpty ? recorded.dosage : slot.dose.dosage,
        scheduledAt: slot.dose.scheduledAt,
        remindersEnabled: slot.dose.remindersEnabled,
        notes: recorded.notes ?? slot.dose.notes,
      );

      if (doseId != enriched.id) {
        _todaySlotsByDoseId.remove(doseId);
      }
      _todaySlotsByDoseId[enriched.id] = _TodayDoseSlot(
        medicationId: slot.medicationId,
        scheduledTime: slot.scheduledTime,
        dose: enriched,
      );
      return enriched;
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Fetches dose history for [medicationId] via
  /// `GET /medications/{id}/doses?date=|days=`.
  Future<List<MedicationDose>> getDosesForMedication(
    int medicationId, {
    DateTime? date,
    int? days,
  }) async {
    try {
      final query = <String, dynamic>{
        if (date != null) 'date': _formatLocalDate(date.toLocal()),
        if (date == null && days != null) 'days': days,
      };
      final response = await _apiClient.get(
        '/medications/$medicationId/doses',
        queryParameters: query.isEmpty ? null : query,
      );

      if (response is! List) {
        throw ApiException(
          'Unexpected response format from medication doses endpoint.',
        );
      }

      return response
          .whereType<Map>()
          .map(
            (entry) => _mapDoseRecord(
              entry,
              fallbackMedicationId: medicationId,
            ),
          )
          .toList(growable: false);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<List<MedicationDose>> getRecentDoses() async {
    try {
      final meds = _medicationsById.isNotEmpty
          ? _medicationsById.values.toList(growable: false)
          : await getMedications();
      final todaySchedule = await getTodaySchedule();

      final byId = <int, MedicationDose>{};
      final seenMedTimeDay = <String>{};

      for (final dose in todaySchedule.items) {
        byId[dose.id] = dose;
        seenMedTimeDay.add(_doseDedupeKey(dose));
      }

      if (meds.isNotEmpty) {
        final perMedLists = await Future.wait<List<MedicationDose>>(
          meds.map(
            (med) => getDosesForMedication(med.id, days: _recentDays),
          ),
        );
        for (final list in perMedLists) {
          for (final dose in list) {
            if (byId.containsKey(dose.id)) continue;
            if (seenMedTimeDay.contains(_doseDedupeKey(dose))) continue;
            byId[dose.id] = dose;
          }
        }
      }

      final combined = byId.values.toList()
        ..sort((a, b) {
          final timeCmp = b.scheduledAt.compareTo(a.scheduledAt);
          if (timeCmp != 0) return timeCmp;
          return b.id.compareTo(a.id);
        });
      return List<MedicationDose>.unmodifiable(combined);
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  /// Fetches weekly adherence stats via
  /// `GET /medications/adherence?week=YYYY-MM-DD`.
  Future<WeeklyMedicationAdherence> getWeeklyAdherence({DateTime? week}) async {
    try {
      final weekParam = _formatLocalDate((week ?? _clock()).toLocal());
      final response = await _apiClient.get(
        '/medications/adherence',
        queryParameters: <String, dynamic>{'week': weekParam},
      );

      if (response is! Map) {
        throw ApiException(
          'Unexpected response format from medication adherence endpoint.',
        );
      }

      final json = Map<String, dynamic>.from(response);
      int? taken = _firstInt(json, const <String>[
        'taken',
        'taken_doses',
        'doses_taken',
        'total_taken',
        'weekly_taken',
      ]);
      int? scheduled = _firstInt(json, const <String>[
        'scheduled',
        'scheduled_doses',
        'doses_scheduled',
        'total_scheduled',
        'expected',
        'expected_doses',
        'weekly_total',
      ]);

      final byDay = json['by_day'];
      if ((taken == null || scheduled == null) && byDay is List) {
        var dayTaken = 0;
        var dayScheduled = 0;
        var hasCounts = false;
        for (final entry in byDay) {
          if (entry is! Map) continue;
          final map = Map<String, dynamic>.from(entry);
          final t = _asInt(map['taken']);
          final s = _asInt(map['scheduled']);
          if (t != null || s != null) {
            hasCounts = true;
            dayTaken += t ?? 0;
            dayScheduled += s ?? 0;
          }
        }
        if (hasCounts) {
          taken ??= dayTaken;
          scheduled ??= dayScheduled;
        }
      }

      return WeeklyMedicationAdherence(
        weekStart: (json['week_start'] as String?) ?? '',
        weekEnd: (json['week_end'] as String?) ?? '',
        adherencePercent: _asDouble(json['adherence_percent']),
        taken: taken,
        scheduled: scheduled,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  @override
  Future<MedicationSummary> getSummary({DateTime? date, DateTime? week}) async {
    try {
      final results = await Future.wait<dynamic>([
        getTodaySchedule(date: date),
        getWeeklyAdherence(week: week),
      ]);

      final today = results[0] as TodayMedicationSchedule;
      final adherence = results[1] as WeeklyMedicationAdherence;

      int weeklyTaken;
      int weeklyTotal;
      if (adherence.scheduled != null && adherence.taken != null) {
        weeklyTaken = adherence.taken!;
        weeklyTotal = adherence.scheduled!;
      } else if (adherence.scheduled != null &&
          adherence.adherencePercent != null) {
        weeklyTotal = adherence.scheduled!;
        weeklyTaken =
            (weeklyTotal * adherence.adherencePercent! / 100.0).round();
      } else if (adherence.adherencePercent != null) {
        final pct = adherence.adherencePercent!.clamp(0.0, 100.0);
        if (pct == 0 && today.scheduled == 0) {
          weeklyTaken = 0;
          weeklyTotal = 0;
        } else if (pct == 0) {
          weeklyTaken = 0;
          weeklyTotal = today.scheduled;
        } else {
          weeklyTaken = pct.round();
          weeklyTotal = 100;
        }
      } else {
        weeklyTaken = today.taken;
        weeklyTotal = today.scheduled;
      }

      return MedicationSummary(
        todayTaken: today.taken,
        todayTotal: today.scheduled,
        weeklyTaken: weeklyTaken,
        weeklyTotal: weeklyTotal,
      );
    } catch (e) {
      throw ApiException.from(e);
    }
  }

  Medication _mapMedication(Map raw) {
    final json = Map<String, dynamic>.from(raw);
    final rawTimes = json['times'];
    final parsedTimes = rawTimes is List
        ? rawTimes
            .map((t) => normalizeTimeTo24Hour(t.toString()))
            .where((t) => t.isNotEmpty)
            .toList(growable: false)
        : const <String>[];

    final instructions =
        (json['instructions'] as String?) ?? (json['notes'] as String?);
    final trimmedInstructions = instructions?.trim();

    return Medication(
      id: _asInt(json['id']) ?? 0,
      userId: (json['user_id'] ?? '').toString(),
      name: (json['name'] as String?) ?? '',
      dosage: (json['dosage'] as String?) ?? '',
      form: (json['form'] as String?)?.trim().isNotEmpty == true
          ? (json['form'] as String).trim()
          : 'Tablet',
      frequency: frequencyFromApi(json['frequency'] as String?),
      times: parsedTimes,
      remindersEnabled: (json['reminders_enabled'] as bool?) ??
          (json['active'] as bool?) ??
          true,
      notes: (trimmedInstructions != null && trimmedInstructions.isNotEmpty)
          ? trimmedInstructions
          : null,
    );
  }

  _TodayDoseSlot _mapTodayScheduleItem(Map raw, DateTime scheduleDay) {
    final json = Map<String, dynamic>.from(raw);
    final medicationId = _asInt(json['medication_id']) ?? 0;
    final cachedMed = _medicationsById[medicationId];
    final rawTime =
        (json['time'] as String?) ?? (json['scheduled_time'] as String?);
    final timeStr = (rawTime != null && rawTime.trim().isNotEmpty)
        ? normalizeTimeTo24Hour(rawTime)
        : null;
    final scheduledAt = timeStr != null
        ? _combineLocalDateAndTime(scheduleDay, timeStr)
        : DateTime(scheduleDay.year, scheduleDay.month, scheduleDay.day);
    final status =
        ((json['status'] as String?) ?? 'pending').trim().toLowerCase();
    final isTaken = status == 'taken';
    final takenAt = isTaken ? _parseNullableUtcToLocal(json['taken_at']) : null;
    final backendDoseId = _asInt(json['dose_id']) ?? _asInt(json['id']);
    final doseId = backendDoseId ?? _syntheticDoseId(medicationId, timeStr);

    final dose = MedicationDose(
      id: doseId,
      medicationId: medicationId,
      medicationName:
          (json['name'] as String?) ??
          (json['medication_name'] as String?) ??
          cachedMed?.name ??
          '',
      dosage: (json['dosage'] as String?) ?? cachedMed?.dosage ?? '',
      scheduledAt: scheduledAt,
      isTaken: isTaken,
      takenAt: takenAt,
      remindersEnabled: cachedMed?.remindersEnabled ?? true,
      notes: cachedMed?.notes,
    );

    return _TodayDoseSlot(
      medicationId: medicationId,
      scheduledTime: timeStr,
      dose: dose,
    );
  }

  MedicationDose _mapDoseRecord(
    Map raw, {
    int? fallbackMedicationId,
    String? fallbackScheduledTime,
  }) {
    final json = Map<String, dynamic>.from(raw);
    final medicationId =
        _asInt(json['medication_id']) ?? fallbackMedicationId ?? 0;
    final cachedMed = _medicationsById[medicationId];

    final status =
        ((json['status'] as String?) ?? 'taken').trim().toLowerCase();
    final isTaken = status == 'taken';
    final rawTakenAt = _parseNullableUtcToLocal(json['taken_at']);
    final referenceLocal = rawTakenAt ?? _clock().toLocal();

    final scheduledTimeRaw =
        (json['scheduled_time'] as String?) ?? fallbackScheduledTime;
    final scheduledAt = (scheduledTimeRaw != null &&
            scheduledTimeRaw.trim().isNotEmpty)
        ? _combineLocalDateAndTime(
            DateTime(
              referenceLocal.year,
              referenceLocal.month,
              referenceLocal.day,
            ),
            normalizeTimeTo24Hour(scheduledTimeRaw),
          )
        : referenceLocal;

    return MedicationDose(
      id: _asInt(json['id']) ?? 0,
      medicationId: medicationId,
      medicationName: (json['medication_name'] as String?) ??
          (json['name'] as String?) ??
          cachedMed?.name ??
          '',
      dosage: (json['dosage'] as String?) ?? cachedMed?.dosage ?? '',
      scheduledAt: scheduledAt,
      isTaken: isTaken,
      takenAt: isTaken ? rawTakenAt : null,
      remindersEnabled: cachedMed?.remindersEnabled ?? true,
      notes: cachedMed?.notes,
    );
  }

  static int _syntheticDoseId(int medicationId, String? hhmm) {
    if (hhmm == null || hhmm.isEmpty) {
      return -(medicationId * 10000 + 9999);
    }
    final parts = hhmm.split(':');
    final hour = parts.length == 2 ? (int.tryParse(parts[0]) ?? 0) : 0;
    final minute = parts.length == 2 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return -(medicationId * 10000 + hour * 60 + minute + 1);
  }

  static String _doseDedupeKey(MedicationDose dose) {
    final local = dose.scheduledAt.toLocal();
    return '${dose.medicationId}_${_formatLocalDate(local)}_'
        '${_formatTime24Hour(local)}';
  }

  static String _formatLocalDate(DateTime local) {
    final year = local.year.toString().padLeft(4, '0');
    final month = local.month.toString().padLeft(2, '0');
    final day = local.day.toString().padLeft(2, '0');
    return '$year-$month-$day';
  }

  static String _formatTime24Hour(DateTime local) {
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$hour:$minute';
  }

  static DateTime _parseLocalDateOnly(String? raw, DateTime fallback) {
    if (raw == null || raw.isEmpty) {
      return DateTime(fallback.year, fallback.month, fallback.day);
    }
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})').firstMatch(raw.trim());
    if (match == null) {
      return DateTime(fallback.year, fallback.month, fallback.day);
    }
    final year = int.tryParse(match.group(1)!) ?? fallback.year;
    final month = int.tryParse(match.group(2)!) ?? fallback.month;
    final day = int.tryParse(match.group(3)!) ?? fallback.day;
    return DateTime(year, month, day);
  }

  static DateTime _combineLocalDateAndTime(DateTime localDay, String hhmm) {
    final parts = hhmm.split(':');
    final hour = parts.length >= 2 ? (int.tryParse(parts[0]) ?? 8) : 8;
    final minute = parts.length >= 2 ? (int.tryParse(parts[1]) ?? 0) : 0;
    return DateTime(
      localDay.year,
      localDay.month,
      localDay.day,
      hour.clamp(0, 23),
      minute.clamp(0, 59),
    );
  }

  static DateTime? _parseNullableUtcToLocal(dynamic value) {
    if (value == null) return null;
    final raw = value.toString().trim();
    if (raw.isEmpty) return null;
    final hasTimezone = raw.endsWith('Z') ||
        raw.endsWith('z') ||
        RegExp(r'[+-]\d{2}:?\d{2}$').hasMatch(raw);
    final normalized = hasTimezone ? raw : '${raw}Z';
    return DateTime.tryParse(normalized)?.toLocal();
  }

  static int? _asInt(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toInt();
    return int.tryParse(value.toString());
  }

  static double? _asDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static int? _firstInt(Map<String, dynamic> json, List<String> keys) {
    for (final key in keys) {
      final parsed = _asInt(json[key]);
      if (parsed != null) return parsed;
    }
    return null;
  }
}
