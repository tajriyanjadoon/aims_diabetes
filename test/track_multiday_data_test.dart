import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter_test/flutter_test.dart';

Map<int, int> _dayOffsetCounts(Iterable<DateTime> timestamps, DateTime now) {
  final today = DateTime(now.year, now.month, now.day);
  final counts = <int, int>{};
  for (final ts in timestamps) {
    final local = ts.toLocal();
    final day = DateTime(local.year, local.month, local.day);
    final offset = day.difference(today).inDays; // 0 = today, -1 = yesterday...
    counts[offset] = (counts[offset] ?? 0) + 1;
  }
  return counts;
}

void main() {
  group('Water multi-day history & WaterProvider.recentLogs', () {
    test('seeds 7 days (day 0..-6), preserves today 1,200 mL, and never future-dates', () async {
      for (final now in [
        DateTime(2027, 6, 15, 14, 30),
        DateTime(2027, 6, 15, 5, 30),
        DateTime(2027, 6, 15, 0, 15),
      ]) {
        final service = MockWaterService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final recent = await service.getRecentLogs();
        expect(recent, hasLength(22));

        // Sorted newest-first and strictly <= now.
        for (var i = 0; i < recent.length; i++) {
          expect(
            recent[i].recordedAt.isAfter(now),
            isFalse,
            reason: 'Water log ${recent[i].id} should not be after $now',
          );
          if (i > 0) {
            expect(
              recent[i].recordedAt.isAfter(recent[i - 1].recordedAt),
              isFalse,
            );
          }
        }

        final byOffset = _dayOffsetCounts(
          recent.map((l) => l.recordedAt),
          now,
        );
        expect(byOffset, {
          0: 4,
          -1: 4,
          -2: 3,
          -3: 3,
          -4: 3,
          -5: 3,
          -6: 2,
        });

        // Today's data & summary remain untouched.
        final todayLogs = await service.getTodayLogs();
        expect(todayLogs, hasLength(4));
        final summary = await service.getDailySummary();
        expect(summary.totalMl, 1200);
        expect(summary.logsCount, 4);
      }
    });

    test('WaterProvider.recentLogs populates, updates on add/delete, and clears', () async {
      final now = DateTime(2027, 6, 15, 14, 30);
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );
      final provider = WaterProvider(service);

      expect(provider.recentLogs, isEmpty);

      await provider.loadToday();
      expect(provider.recentLogs, hasLength(22));
      expect(provider.todayLogs, hasLength(4));
      expect(provider.summary.totalMl, 1200);

      // Add a new log -> recentLogs & todayLogs both increase.
      final added = await provider.addWater(300);
      expect(added, isTrue);
      expect(provider.recentLogs, hasLength(23));
      expect(provider.todayLogs, hasLength(5));
      expect(provider.summary.totalMl, 1500);

      // Delete an earlier historical log -> recentLogs shrinks, todayLogs unchanged.
      final historyLogId = provider.recentLogs.last.id;
      final deleted = await provider.deleteWater(historyLogId);
      expect(deleted, isTrue);
      expect(provider.recentLogs, hasLength(22));
      expect(provider.recentLogs.any((l) => l.id == historyLogId), isFalse);
      expect(provider.todayLogs, hasLength(5));
      expect(provider.summary.totalMl, 1500);

      // Clear resets recentLogs too.
      provider.clear();
      expect(provider.recentLogs, isEmpty);
      expect(provider.todayLogs, isEmpty);
    });

    test('MockWaterService.getRecentLogs throws ApiException when simulateError is true', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Water history failed',
      );
      await expectLater(
        service.getRecentLogs(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Water history failed',
          ),
        ),
      );
    });
  });

  group('Meals multi-day history & MealProvider.recentMeals', () {
    test('seeds 7 days (day 0..-6), preserves today 910 kcal / 111 g carbs, and never future-dates', () async {
      for (final now in [
        DateTime(2027, 6, 15, 17, 0),
        DateTime(2027, 6, 15, 5, 30),
        DateTime(2027, 6, 15, 0, 15),
      ]) {
        final service = MockMealService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final recent = await service.getRecentMeals();
        expect(recent, hasLength(18));

        // Sorted newest-first and strictly <= now.
        for (var i = 0; i < recent.length; i++) {
          expect(
            recent[i].loggedAt.isAfter(now),
            isFalse,
            reason: 'Meal ${recent[i].id} should not be after $now',
          );
          if (i > 0) {
            expect(
              recent[i].loggedAt.isAfter(recent[i - 1].loggedAt),
              isFalse,
            );
          }
        }

        final byOffset = _dayOffsetCounts(
          recent.map((m) => m.loggedAt),
          now,
        );
        expect(byOffset, {
          0: 3,
          -1: 3,
          -2: 3,
          -3: 2,
          -4: 3,
          -5: 2,
          -6: 2,
        });

        // Today's meals & summary remain untouched.
        final todayMeals = await service.getTodayMeals();
        expect(todayMeals, hasLength(3));
        final summary = await service.getDailySummary();
        expect(summary.totalCalories, 910);
        expect(summary.totalCarbsG, 111);
        expect(summary.totalProteinG, 68);
        expect(summary.totalFatG, 42);
        expect(summary.mealsCount, 3);
      }
    });

    test('MealProvider.recentMeals populates, updates on add/delete, and clears', () async {
      final now = DateTime(2027, 6, 15, 17, 0);
      final service = MockMealService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );
      final provider = MealProvider(service);

      expect(provider.recentMeals, isEmpty);

      await provider.loadToday();
      expect(provider.recentMeals, hasLength(18));
      expect(provider.todayMeals, hasLength(3));
      expect(provider.totalCalories, 910);
      expect(provider.totalCarbsG, 111);

      // Add a new meal -> recentMeals & todayMeals both increase.
      final added = await provider.addMeal(
        mealType: 'Dinner',
        foodName: 'Grilled sea bass & greens',
        carbsG: 18,
        calories: 380,
      );
      expect(added, isTrue);
      expect(provider.recentMeals, hasLength(19));
      expect(provider.todayMeals, hasLength(4));
      expect(provider.totalCalories, 1290);

      // Delete an older historical meal -> recentMeals shrinks, todayMeals unchanged.
      final oldestId = provider.recentMeals.last.id;
      final deleted = await provider.deleteMeal(oldestId);
      expect(deleted, isTrue);
      expect(provider.recentMeals, hasLength(18));
      expect(provider.recentMeals.any((m) => m.id == oldestId), isFalse);
      expect(provider.todayMeals, hasLength(4));
      expect(provider.totalCalories, 1290);

      // Clear resets recentMeals too.
      provider.clear();
      expect(provider.recentMeals, isEmpty);
      expect(provider.todayMeals, isEmpty);
    });

    test('MockMealService.getRecentMeals throws ApiException when simulateError is true', () async {
      final service = MockMealService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Meal history failed',
      );
      await expectLater(
        service.getRecentMeals(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Meal history failed',
          ),
        ),
      );
    });
  });

  group('Medication multi-day history & MedicationProvider.recentDoses', () {
    test('keeps 4-day seed depth (day 0..-3), 11/12 adherence, and clamps takenAt <= now on early clock', () async {
      final earlyMorning = DateTime(2027, 6, 15, 5, 30);
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        clock: () => earlyMorning,
      );

      final recent = await service.getRecentDoses();
      expect(recent, hasLength(12));

      // Sorted newest-first by scheduledAt.
      for (var i = 1; i < recent.length; i++) {
        expect(
          recent[i].scheduledAt.isAfter(recent[i - 1].scheduledAt),
          isFalse,
        );
      }

      // Seed depth unchanged: exactly 4 days (day 0..-3), 3 doses per day.
      final byOffset = _dayOffsetCounts(
        recent.map((d) => d.scheduledAt),
        earlyMorning,
      );
      expect(byOffset, {
        0: 3,
        -1: 3,
        -2: 3,
        -3: 3,
      });

      // All takenAt timestamps are clamped to <= now even at 05:30 AM.
      final takenDoses = recent.where((d) => d.takenAt != null).toList();
      expect(takenDoses, hasLength(11));
      for (final dose in takenDoses) {
        expect(
          dose.takenAt!.isAfter(earlyMorning),
          isFalse,
          reason: 'Dose ${dose.id} takenAt should be <= $earlyMorning',
        );
      }

      // Today's untaken evening dose stays scheduled in the future (20:00).
      final pending = recent.where((d) => !d.isTaken).toList();
      expect(pending, hasLength(1));
      expect(pending.single.scheduledAt.isAfter(earlyMorning), isTrue);

      // Adherence remains 2/3 today and 11/12 (92%) weekly.
      final summary = await service.getSummary();
      expect(summary.todayTaken, 2);
      expect(summary.todayTotal, 3);
      expect(summary.weeklyTaken, 11);
      expect(summary.weeklyTotal, 12);
      expect(summary.weeklyAdherencePercent, 92);
    });

    test('MedicationProvider.recentDoses populates, updates on toggle/add/delete, and clears', () async {
      final now = DateTime(2027, 6, 15, 14, 0);
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );
      final provider = MedicationProvider(service);

      expect(provider.recentDoses, isEmpty);

      await provider.loadToday();
      expect(provider.recentDoses, hasLength(12));
      expect(provider.weeklyTaken, 11);
      expect(provider.weeklyTotal, 12);
      expect(provider.weeklyAdherencePercent, 92);

      // Toggle today's pending dose -> recentDoses reflects isTaken == true.
      final pendingId = provider.pendingDoses.single.id;
      expect(await provider.toggleDoseTaken(pendingId), isTrue);
      final toggled =
          provider.recentDoses.firstWhere((d) => d.id == pendingId);
      expect(toggled.isTaken, isTrue);
      expect(provider.weeklyTaken, 12);

      // Add a medication with 1 daily dose -> recentDoses grows by 1.
      final added = await provider.addMedication(
        name: 'Glimepiride',
        dosage: '2 mg',
        form: 'Tablet',
        frequency: 'Once daily',
        times: const ['07:30'],
      );
      expect(added, isTrue);
      expect(provider.recentDoses, hasLength(13));

      // Delete Vitamin D -> removes its 4 seeded doses across day 0..-3.
      final vitaminD =
          provider.medications.firstWhere((m) => m.name == 'Vitamin D');
      expect(await provider.deleteMedication(vitaminD.id), isTrue);
      expect(provider.recentDoses, hasLength(9));
      expect(
        provider.recentDoses.any((d) => d.medicationId == vitaminD.id),
        isFalse,
      );

      // Clear resets recentDoses too.
      provider.clear();
      expect(provider.recentDoses, isEmpty);
      expect(provider.todayDoses, isEmpty);
    });

    test('MockMedicationService.getRecentDoses throws ApiException when simulateError is true', () async {
      final service = MockMedicationService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Medication history failed',
      );
      await expectLater(
        service.getRecentDoses(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Medication history failed',
          ),
        ),
      );
    });
  });
}
