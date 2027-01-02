import 'package:aims_diabetes/models/medication_model.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/services/medication_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Counting wrapper used to verify [MedicationProvider]'s duplicate-request guard.
class _CountingMedicationService implements MedicationService {
  _CountingMedicationService(this._inner);

  final MedicationService _inner;
  int getMedicationsCalls = 0;

  @override
  Future<List<Medication>> getMedications() {
    getMedicationsCalls++;
    return _inner.getMedications();
  }

  @override
  Future<List<MedicationDose>> getTodayDoses() => _inner.getTodayDoses();

  @override
  Future<List<MedicationDose>> getRecentDoses() => _inner.getRecentDoses();

  @override
  Future<MedicationDose> toggleDoseTaken(int doseId) =>
      _inner.toggleDoseTaken(doseId);

  @override
  Future<void> deleteDose(int medicationId, int doseId) =>
      _inner.deleteDose(medicationId, doseId);

  @override
  Future<Medication> addMedication({
    required String name,
    required String dosage,
    required String form,
    required String frequency,
    required List<String> times,
    bool remindersEnabled = true,
    String? notes,
  }) =>
      _inner.addMedication(
        name: name,
        dosage: dosage,
        form: form,
        frequency: frequency,
        times: times,
        remindersEnabled: remindersEnabled,
        notes: notes,
      );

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
  }) =>
      _inner.updateMedication(
        id,
        name: name,
        dosage: dosage,
        form: form,
        frequency: frequency,
        times: times,
        remindersEnabled: remindersEnabled,
        notes: notes,
      );

  @override
  Future<void> deleteMedication(int id) => _inner.deleteMedication(id);

  @override
  Future<MedicationSummary> getSummary() => _inner.getSummary();
}

void main() {
  group('MedicationProvider', () {
    test(
      'initial load populates medications, todayDoses, pendingDoses, summary (2/3, 11/12), and hasLoaded',
      () async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);

        expect(provider.hasLoaded, isFalse);
        expect(provider.isEmpty, isTrue);

        await provider.loadToday();

        expect(provider.isLoading, isFalse);
        expect(provider.hasLoaded, isTrue);
        expect(provider.isEmpty, isFalse);
        expect(provider.errorMessage, isNull);
        expect(provider.medications, hasLength(2));
        expect(provider.todayDoses, hasLength(3));
        expect(provider.pendingDoses, hasLength(1));
        expect(provider.todayTaken, 2);
        expect(provider.todayTotal, 3);
        expect(provider.todayProgress, closeTo(2 / 3, 0.0001));
        expect(provider.weeklyTaken, 11);
        expect(provider.weeklyTotal, 12);
        expect(provider.weeklyAdherencePercent, 92);
      },
    );

    test('simulateError sets errorMessage without crashing', () async {
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Medication network error',
      );
      final provider = MedicationProvider(service);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, 'Medication network error');
      expect(provider.medications, isEmpty);
      expect(provider.todayDoses, isEmpty);
    });

    test(
      'toggleDoseTaken toggles isSaving, flips dose, and updates today & weekly counts',
      () async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);
        await provider.loadToday();

        final pendingId = provider.pendingDoses.single.id;
        final savingStates = <bool>[];
        provider.addListener(() => savingStates.add(provider.isSaving));

        final ok = await provider.toggleDoseTaken(pendingId);

        expect(ok, isTrue);
        expect(savingStates, contains(true));
        expect(provider.isSaving, isFalse);
        expect(provider.todayTaken, 3);
        expect(provider.todayTotal, 3);
        expect(provider.weeklyTaken, 12);
        expect(provider.weeklyTotal, 12);
        expect(provider.weeklyAdherencePercent, 100);
        expect(provider.pendingDoses, isEmpty);

        // Toggle back to pending
        final okUndo = await provider.toggleDoseTaken(pendingId);
        expect(okUndo, isTrue);
        expect(provider.todayTaken, 2);
        expect(provider.weeklyTaken, 11);
        expect(provider.weeklyAdherencePercent, 92);
        expect(provider.pendingDoses, hasLength(1));
      },
    );

    test(
      'toggleDoseTaken surfaces ApiException message and returns false on error',
      () async {
        final service = MockMedicationService(
          simulatedDelay: Duration.zero,
          simulateError: true,
          simulatedErrorMessage: 'Failed to update dose',
        );
        final provider = MedicationProvider(service);

        final ok = await provider.toggleDoseTaken(101);

        expect(ok, isFalse);
        expect(provider.isSaving, isFalse);
        expect(provider.errorMessage, 'Failed to update dose');
      },
    );

    test(
      'addMedication adds regimen and today untaken doses and refreshes summary',
      () async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);
        await provider.loadToday();

        final ok = await provider.addMedication(
          name: 'Glimepiride',
          dosage: '2 mg',
          form: 'Tablet',
          frequency: 'Once daily',
          times: const ['07:30'],
          remindersEnabled: true,
        );

        expect(ok, isTrue);
        expect(provider.isSaving, isFalse);
        expect(provider.medications, hasLength(3));
        expect(provider.todayDoses, hasLength(4));
        expect(provider.pendingDoses, hasLength(2));
        expect(provider.todayTaken, 2);
        expect(provider.todayTotal, 4);
        expect(provider.weeklyTaken, 11);
        expect(provider.weeklyTotal, 13);
      },
    );

    test(
      'updateMedication updates regimen in place without duplicating and findByName matches case-insensitively',
      () async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);
        await provider.loadToday();

        final existing = provider.findByName('  metformin ');
        expect(existing, isNotNull);
        expect(existing!.id, 1);
        expect(provider.findByName('Metformin', excludeId: 1), isNull);

        final ok = await provider.updateMedication(
          existing.id,
          dosage: '1000 mg',
        );
        expect(ok, isTrue);
        expect(provider.medications, hasLength(2));
        expect(
          provider.medications.firstWhere((m) => m.id == existing.id).dosage,
          '1000 mg',
        );
      },
    );

    test(
      'deleteMedication removes regimen and its doses and refreshes summary',
      () async {
        final service = MockMedicationService(simulatedDelay: Duration.zero);
        final provider = MedicationProvider(service);
        await provider.loadToday();

        final vitaminD = provider.medications.firstWhere(
          (m) => m.name == 'Vitamin D',
        );
        final ok = await provider.deleteMedication(vitaminD.id);

        expect(ok, isTrue);
        expect(provider.medications, hasLength(1));
        expect(provider.todayDoses, hasLength(2));
        expect(provider.todayTaken, 1);
        expect(provider.todayTotal, 2);
        expect(provider.weeklyTaken, 7);
        expect(provider.weeklyTotal, 8);
      },
    );

    test('clear resets all cached state for logout', () async {
      final service = MockMedicationService(simulatedDelay: Duration.zero);
      final provider = MedicationProvider(service);
      await provider.loadToday();

      expect(provider.hasLoaded, isTrue);
      expect(provider.medications, isNotEmpty);

      provider.clear();

      expect(provider.isLoading, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.medications, isEmpty);
      expect(provider.todayDoses, isEmpty);
      expect(provider.todayTotal, 0);
      expect(provider.weeklyTotal, 0);
    });

    test(
      'duplicate-request guard prevents concurrent and redundant loads',
      () async {
        final counting = _CountingMedicationService(
          MockMedicationService(
            simulatedDelay: const Duration(milliseconds: 20),
          ),
        );
        final provider = MedicationProvider(counting);

        // Fire two concurrent loads -> only one hits the service.
        await Future.wait([provider.loadToday(), provider.loadToday()]);
        expect(counting.getMedicationsCalls, 1);

        // Already loaded without refresh -> skipped.
        await provider.loadToday();
        expect(counting.getMedicationsCalls, 1);

        // Explicit refresh -> executes.
        await provider.loadToday(refresh: true);
        expect(counting.getMedicationsCalls, 2);
      },
    );
  });
}
