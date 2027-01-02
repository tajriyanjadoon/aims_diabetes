import 'package:flutter/foundation.dart';

import '../core/network/api_exception.dart';
import '../models/medication_model.dart';
import '../services/medication_service.dart';
import '../services/mock_medication_service.dart';

/// State management provider for the Medication Tracking module.
///
/// Implements [ChangeNotifier] following the Provider architecture.
/// Manages active regimens ([medications]), today's scheduled dose instances
/// ([todayDoses]), and today/weekly adherence counts ([summary]), defaulting
/// to [MockMedicationService] for offline development unless a custom
/// [MedicationService] is injected.
class MedicationProvider extends ChangeNotifier {
  MedicationProvider([
    MedicationService? service,
    DateTime Function()? clock,
  ])  : _service = service ?? MockMedicationService(),
        _clock = clock ?? DateTime.now;

  final MedicationService _service;
  final DateTime Function() _clock;

  /// Current local timestamp (injectable for deterministic testing).
  DateTime now() => _clock();

  bool _isLoading = false;
  bool _isSaving = false;
  String? _errorMessage;
  List<Medication> _medications = const [];
  List<MedicationDose> _todayDoses = const [];
  List<MedicationDose> _recentDoses = const [];
  MedicationSummary _summary = const MedicationSummary.empty();
  bool _hasLoaded = false;

  // ── Public Getters ────────────────────────────────────────────────────────

  /// True while medications, today's doses, and summary are being fetched.
  bool get isLoading => _isLoading;

  /// True while a dose toggle, add, or delete operation is in progress.
  bool get isSaving => _isSaving;

  /// Latest user-facing error message from a failed operation, or `null`.
  String? get errorMessage => _errorMessage;

  /// Unmodifiable list of active medication regimens.
  List<Medication> get medications => List<Medication>.unmodifiable(_medications);

  /// Unmodifiable list of today's scheduled doses ordered chronologically.
  List<MedicationDose> get todayDoses =>
      List<MedicationDose>.unmodifiable(_todayDoses);

  /// Unmodifiable list of recent scheduled doses across available days,
  /// ordered newest-first by [MedicationDose.scheduledAt].
  List<MedicationDose> get recentDoses =>
      List<MedicationDose>.unmodifiable(_recentDoses);

  /// Aggregated today and 7-day weekly adherence counts.
  MedicationSummary get summary => _summary;

  /// True once at least one load has completed successfully.
  bool get hasLoaded => _hasLoaded;

  /// True when no medications and no doses for today exist.
  bool get isEmpty => _medications.isEmpty && _todayDoses.isEmpty;

  /// Today's untaken doses (convenience getter for schedules and reminders).
  List<MedicationDose> get pendingDoses => List<MedicationDose>.unmodifiable(
        _todayDoses.where((dose) => !dose.isTaken),
      );

  /// Number of today's doses marked taken.
  int get todayTaken => _summary.todayTaken;

  /// Total number of doses scheduled for today.
  int get todayTotal => _summary.todayTotal;

  /// Normalized adherence progress for today (`0.0`–`1.0`).
  double get todayProgress => _summary.todayProgress;

  /// Number of doses marked taken in the 7-day weekly window.
  int get weeklyTaken => _summary.weeklyTaken;

  /// Total number of scheduled doses in the 7-day weekly window.
  int get weeklyTotal => _summary.weeklyTotal;

  /// Rounded weekly adherence percentage (`0`–`100`).
  int get weeklyAdherencePercent => _summary.weeklyAdherencePercent;

  // ── Actions ───────────────────────────────────────────────────────────────

  /// Loads active medications, today's scheduled doses, and summary together.
  ///
  /// - Ignores duplicate calls while a load is already in progress.
  /// - Skips redundant fetches if already loaded unless [refresh] is `true`.
  Future<void> loadToday({bool refresh = false}) async {
    if (_isLoading) return;
    if (_hasLoaded && !refresh) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _medications = await _service.getMedications();
      _todayDoses = await _service.getTodayDoses();
      _recentDoses = await _service.getRecentDoses();
      _summary = await _service.getSummary();
      _hasLoaded = true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Toggles a scheduled dose's taken status and refreshes today's doses and
  /// summary so both today and weekly adherence counts stay in sync.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> toggleDoseTaken(int doseId) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.toggleDoseTaken(doseId);
      _todayDoses = await _service.getTodayDoses();
      _recentDoses = await _service.getRecentDoses();
      _summary = await _service.getSummary();
      _hasLoaded = true;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Adds a new medication regimen (generating today's untaken doses) and
  /// refreshes regimens, today's doses, and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> addMedication({
    required String name,
    required String dosage,
    required String form,
    required String frequency,
    required List<String> times,
    bool remindersEnabled = true,
    String? notes,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.addMedication(
        name: name,
        dosage: dosage,
        form: form,
        frequency: frequency,
        times: times,
        remindersEnabled: remindersEnabled,
        notes: notes,
      );
      _medications = await _service.getMedications();
      _todayDoses = await _service.getTodayDoses();
      _recentDoses = await _service.getRecentDoses();
      _summary = await _service.getSummary();
      _hasLoaded = true;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Returns an existing medication matching [name] (trimmed,
  /// case-insensitive), or `null` if none exists. Optionally excludes
  /// [excludeId] when editing.
  Medication? findByName(String name, {int? excludeId}) {
    final target = name.trim().toLowerCase();
    if (target.isEmpty) return null;
    for (final med in _medications) {
      if (excludeId != null && med.id == excludeId) continue;
      if (med.name.trim().toLowerCase() == target) return med;
    }
    return null;
  }

  /// Updates an existing medication regimen by [id] (`PUT /medications/{id}`)
  /// and refreshes regimens, today's doses, and summary while preserving
  /// existing dose history.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> updateMedication(
    int id, {
    String? name,
    String? dosage,
    String? form,
    String? frequency,
    List<String>? times,
    bool? remindersEnabled,
    String? notes,
  }) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.updateMedication(
        id,
        name: name,
        dosage: dosage,
        form: form,
        frequency: frequency,
        times: times,
        remindersEnabled: remindersEnabled,
        notes: notes,
      );
      _medications = await _service.getMedications();
      _todayDoses = await _service.getTodayDoses();
      _recentDoses = await _service.getRecentDoses();
      _summary = await _service.getSummary();
      _hasLoaded = true;
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Deletes a medication regimen by [id] (along with its doses) and refreshes
  /// regimens, today's doses, and summary.
  ///
  /// Returns `true` on success or `false` on failure (with [errorMessage] set).
  Future<bool> deleteMedication(int id) async {
    if (_isSaving) return false;

    _isSaving = true;
    _errorMessage = null;
    notifyListeners();

    try {
      await _service.deleteMedication(id);
      _medications = await _service.getMedications();
      _todayDoses = await _service.getTodayDoses();
      _recentDoses = await _service.getRecentDoses();
      _summary = await _service.getSummary();
      return true;
    } catch (e) {
      _errorMessage = e is ApiException ? e.message : e.toString();
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  /// Resets all cached medication state (called on logout for shared-device privacy).
  void clear() {
    _isLoading = false;
    _isSaving = false;
    _errorMessage = null;
    _medications = const [];
    _todayDoses = const [];
    _recentDoses = const [];
    _summary = const MedicationSummary.empty();
    _hasLoaded = false;
    notifyListeners();
  }
}
