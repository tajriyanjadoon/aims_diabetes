import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/medication_model.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Medication models', () {
    test('Medication fromJson, toJson, and copyWith round-trip cleanly', () {
      final json = {
        'id': 7,
        'user_id': 'u_1',
        'name': 'Metformin',
        'dosage': '500 mg',
        'form': 'Tablet',
        'frequency': 'Twice daily',
        'times': ['08:00', '20:00'],
        'reminders_enabled': true,
        'notes': 'With meals',
      };

      final med = Medication.fromJson(json);
      expect(med.id, 7);
      expect(med.userId, 'u_1');
      expect(med.name, 'Metformin');
      expect(med.dosage, '500 mg');
      expect(med.form, 'Tablet');
      expect(med.frequency, 'Twice daily');
      expect(med.times, ['08:00', '20:00']);
      expect(med.remindersEnabled, isTrue);
      expect(med.notes, 'With meals');

      final serialized = med.toJson();
      expect(serialized['name'], 'Metformin');
      expect(serialized['times'], ['08:00', '20:00']);
      expect(serialized['reminders_enabled'], isTrue);

      final updated = med.copyWith(remindersEnabled: false, clearNotes: true);
      expect(updated.remindersEnabled, isFalse);
      expect(updated.notes, isNull);
      expect(updated.name, 'Metformin');
    });

    test('MedicationDose fromJson, toJson, and copyWith handle takenAt', () {
      final json = {
        'id': 101,
        'medication_id': 1,
        'medication_name': 'Metformin',
        'dosage': '500 mg',
        'scheduled_at': '2026-11-27T08:00:00Z',
        'is_taken': true,
        'taken_at': '2026-11-27T08:05:00Z',
        'reminders_enabled': true,
        'notes': 'With meals',
      };

      final dose = MedicationDose.fromJson(json);
      expect(dose.id, 101);
      expect(dose.medicationId, 1);
      expect(dose.isTaken, isTrue);
      expect(dose.takenAt, isNotNull);

      final pending = dose.copyWith(isTaken: false, clearTakenAt: true);
      expect(pending.isTaken, isFalse);
      expect(pending.takenAt, isNull);

      final serialized = pending.toJson();
      expect(serialized['is_taken'], isFalse);
      expect(serialized.containsKey('taken_at'), isFalse);
    });

    test('MedicationSummary.empty() returns zeroed counts and ratios', () {
      const empty = MedicationSummary.empty();
      expect(empty.todayTaken, 0);
      expect(empty.todayTotal, 0);
      expect(empty.weeklyTaken, 0);
      expect(empty.weeklyTotal, 0);
      expect(empty.todayProgress, 0.0);
      expect(empty.weeklyProgress, 0.0);
      expect(empty.weeklyAdherencePercent, 0);
    });
  });

  group('MockMedicationService', () {
    test(
      'seeded store matches Figma 10 · Medication (today 2/3, weekly 11/12 = 92%)',
      () async {
        final service = MockMedicationService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2027, 4, 15, 14, 0),
        );

        final meds = await service.getMedications();
        expect(meds, hasLength(2));
        expect(meds[0].name, 'Metformin');
        expect(meds[0].dosage, '500 mg');
        expect(meds[0].form, 'Tablet');
        expect(meds[0].frequency, 'Twice daily');
        expect(meds[0].times, ['08:00', '20:00']);
        expect(meds[1].name, 'Vitamin D');
        expect(meds[1].dosage, '1000 IU');
        expect(meds[1].form, 'Capsule');
        expect(meds[1].frequency, 'Once daily');
        expect(meds[1].times, ['09:00']);

        final todayDoses = await service.getTodayDoses();
        expect(todayDoses, hasLength(3));
        // Chronological order: 08:00, 09:00, 20:00
        expect(todayDoses[0].medicationName, 'Metformin');
        expect(todayDoses[0].scheduledAt.hour, 8);
        expect(todayDoses[0].isTaken, isTrue);

        expect(todayDoses[1].medicationName, 'Vitamin D');
        expect(todayDoses[1].scheduledAt.hour, 9);
        expect(todayDoses[1].isTaken, isTrue);

        expect(todayDoses[2].medicationName, 'Metformin');
        expect(todayDoses[2].scheduledAt.hour, 20);
        expect(todayDoses[2].isTaken, isFalse);
        expect(todayDoses[2].takenAt, isNull);

        final summary = await service.getSummary();
        expect(summary.todayTaken, 2);
        expect(summary.todayTotal, 3);
        expect(summary.todayProgress, closeTo(2 / 3, 0.0001));
        expect(summary.weeklyTaken, 11);
        expect(summary.weeklyTotal, 12);
        expect(summary.weeklyProgress, closeTo(11 / 12, 0.0001));
        expect(summary.weeklyAdherencePercent, 92);
      },
    );

    test(
      'clamps seeded takenAt to not be in the future on early-morning clocks while keeping upcoming scheduledAt',
      () async {
        final earlyMorning = DateTime(2027, 4, 15, 6, 0);
        final service = MockMedicationService(
          simulatedDelay: Duration.zero,
          clock: () => earlyMorning,
        );

        final todayDoses = await service.getTodayDoses();
        expect(todayDoses, hasLength(3));

        // Taken morning doses have takenAt clamped to <= now (06:00).
        expect(todayDoses[0].isTaken, isTrue);
        expect(todayDoses[0].takenAt, isNotNull);
        expect(todayDoses[0].takenAt!.isAfter(earlyMorning), isFalse);
        expect(todayDoses[0].takenAt, earlyMorning);

        expect(todayDoses[1].isTaken, isTrue);
        expect(todayDoses[1].takenAt, isNotNull);
        expect(todayDoses[1].takenAt!.isAfter(earlyMorning), isFalse);
        expect(todayDoses[1].takenAt, earlyMorning);

        // Upcoming evening dose remains scheduled in the future at 20:00.
        expect(todayDoses[2].isTaken, isFalse);
        expect(todayDoses[2].takenAt, isNull);
        expect(todayDoses[2].scheduledAt.hour, 20);
        expect(todayDoses[2].scheduledAt.isAfter(earlyMorning), isTrue);
      },
    );

    test(
      'toggleDoseTaken flips isTaken, sets/clears takenAt, and updates today & weekly summary',
      () async {
        final now = DateTime(2027, 4, 15, 20, 10);
        final service = MockMedicationService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final todayDoses = await service.getTodayDoses();
        final pendingDose = todayDoses.last;
        expect(pendingDose.isTaken, isFalse);

        // Mark pending dose as taken -> 3/3 today, 12/12 (100%) weekly
        final markedTaken = await service.toggleDoseTaken(pendingDose.id);
        expect(markedTaken.isTaken, isTrue);
        expect(markedTaken.takenAt, now);

        var summary = await service.getSummary();
        expect(summary.todayTaken, 3);
        expect(summary.todayTotal, 3);
        expect(summary.weeklyTaken, 12);
        expect(summary.weeklyTotal, 12);
        expect(summary.weeklyAdherencePercent, 100);

        // Toggle back to pending -> 2/3 today, 11/12 (92%) weekly, takenAt cleared
        final markedPending = await service.toggleDoseTaken(pendingDose.id);
        expect(markedPending.isTaken, isFalse);
        expect(markedPending.takenAt, isNull);

        summary = await service.getSummary();
        expect(summary.todayTaken, 2);
        expect(summary.todayTotal, 3);
        expect(summary.weeklyTaken, 11);
        expect(summary.weeklyTotal, 12);
        expect(summary.weeklyAdherencePercent, 92);
      },
    );

    test(
      'addMedication adds regimen and generates today untaken doses from times',
      () async {
        final service = MockMedicationService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2027, 4, 15, 10, 0),
        );

        final added = await service.addMedication(
          name: 'Atorvastatin',
          dosage: '20 mg',
          form: 'Tablet',
          frequency: 'Twice daily',
          times: const ['07:30', '9:00 PM'],
          remindersEnabled: true,
        );

        expect(added.name, 'Atorvastatin');
        expect(added.times, ['07:30', '9:00 PM']);

        final meds = await service.getMedications();
        expect(meds, hasLength(3));

        final todayDoses = await service.getTodayDoses();
        // 3 seeded + 2 generated = 5 doses today, sorted chronologically
        expect(todayDoses, hasLength(5));
        expect(todayDoses.first.medicationName, 'Atorvastatin');
        expect(todayDoses.first.scheduledAt.hour, 7);
        expect(todayDoses.first.scheduledAt.minute, 30);
        expect(todayDoses.first.isTaken, isFalse);

        expect(todayDoses.last.medicationName, 'Atorvastatin');
        expect(todayDoses.last.scheduledAt.hour, 21);
        expect(todayDoses.last.scheduledAt.minute, 0);
        expect(todayDoses.last.isTaken, isFalse);

        final summary = await service.getSummary();
        expect(summary.todayTaken, 2);
        expect(summary.todayTotal, 5);
        expect(summary.weeklyTaken, 11);
        expect(summary.weeklyTotal, 14);
      },
    );

    test('deleteMedication removes regimen and all associated doses', () async {
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2027, 4, 15, 10, 0),
      );

      // Delete Vitamin D (id: 2 -> 1 dose/day × 4 days = 4 taken doses)
      await service.deleteMedication(2);

      final meds = await service.getMedications();
      expect(meds, hasLength(1));
      expect(meds.single.name, 'Metformin');

      final todayDoses = await service.getTodayDoses();
      expect(todayDoses, hasLength(2));
      expect(todayDoses.every((d) => d.medicationId == 1), isTrue);

      final summary = await service.getSummary();
      expect(summary.todayTaken, 1);
      expect(summary.todayTotal, 2);
      expect(summary.weeklyTaken, 7);
      expect(summary.weeklyTotal, 8);
    });

    test('empty store returns empty lists and zeroed summary', () async {
      final service = MockMedicationService(
        initialMedications: const [],
        initialDoses: const [],
        simulatedDelay: Duration.zero,
      );

      expect(await service.getMedications(), isEmpty);
      expect(await service.getTodayDoses(), isEmpty);

      final summary = await service.getSummary();
      expect(summary.todayTaken, 0);
      expect(summary.todayTotal, 0);
      expect(summary.weeklyTaken, 0);
      expect(summary.weeklyTotal, 0);
      expect(summary.todayProgress, 0.0);
      expect(summary.weeklyAdherencePercent, 0);
    });

    test('simulateError throws ApiException on all operations', () async {
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Medication service unavailable',
      );

      await expectLater(
        service.getMedications(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Medication service unavailable',
          ),
        ),
      );
      await expectLater(service.getTodayDoses(), throwsA(isA<ApiException>()));
      await expectLater(service.getSummary(), throwsA(isA<ApiException>()));
      await expectLater(
        service.toggleDoseTaken(101),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.addMedication(
          name: 'Test',
          dosage: '10 mg',
          form: 'Tablet',
          frequency: 'Once daily',
          times: const ['08:00'],
        ),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.deleteMedication(1),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
