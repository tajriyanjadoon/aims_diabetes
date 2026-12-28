import 'package:aims_diabetes/core/dummy_data/dummy_exercise.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/utils/validators.dart';
import 'package:aims_diabetes/models/exercise_model.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('ExerciseLog model', () {
    test('fromJson parses backend payload with UTC timestamp and nullable calories',
        () {
      final withCalories = ExerciseLog.fromJson({
        'id': 7,
        'user_id': 'user_1',
        'activity': 'Walk',
        'duration_min': 30,
        'calories': 230,
        'intensity': 'Moderate',
        'performed_at': '2026-12-01T07:00:00',
      });

      expect(withCalories.id, 7);
      expect(withCalories.userId, 'user_1');
      expect(withCalories.activity, 'Walk');
      expect(withCalories.durationMin, 30);
      expect(withCalories.calories, 230);
      expect(withCalories.intensity, 'Moderate');
      expect(
        withCalories.performedAt.toUtc(),
        DateTime.utc(2026, 12, 1, 7, 0, 0),
      );

      final withoutCalories = ExerciseLog.fromJson({
        'id': 8,
        'user_id': 'user_1',
        'activity': 'Yoga',
        'duration_min': 15,
        'calories': null,
        'intensity': 'Low',
        'performed_at': '2026-12-01T18:00:00Z',
      });
      expect(withoutCalories.calories, isNull);
    });

    test('toJson serializes create payload and omits null calories', () {
      final performed = DateTime.utc(2026, 12, 1, 7, 0).toLocal();
      final withCal = ExerciseLog(
        id: 1,
        userId: 'u1',
        activity: 'Run',
        durationMin: 25,
        calories: 260,
        intensity: 'High',
        performedAt: performed,
      );

      final jsonWithCal = withCal.toJson();
      expect(jsonWithCal['activity'], 'Run');
      expect(jsonWithCal['duration_min'], 25);
      expect(jsonWithCal['calories'], 260);
      expect(jsonWithCal['intensity'], 'High');
      expect(jsonWithCal['performed_at'], '2026-12-01T07:00:00.000Z');
      expect(jsonWithCal.containsKey('id'), isFalse);

      final noCal = ExerciseLog(
        id: 2,
        userId: 'u1',
        activity: 'Yoga',
        durationMin: 15,
        calories: null,
        intensity: 'Low',
        performedAt: performed,
      );
      expect(noCal.toJson().containsKey('calories'), isFalse);
    });
  });

  group('ExerciseSummary model', () {
    test('computes progress, goalMet, clamping, and empty state', () {
      const below = ExerciseSummary(
        todayMinutes: 42,
        dailyGoalMinutes: 60,
        todayCalories: 320,
        todayCount: 2,
        weeklyTotalMinutes: 212,
      );
      expect(below.progress, closeTo(0.7, 0.0001));
      expect(below.goalMet, isFalse);

      const met = ExerciseSummary(
        todayMinutes: 75,
        dailyGoalMinutes: 60,
        todayCalories: 500,
        todayCount: 3,
        weeklyTotalMinutes: 245,
      );
      expect(met.progress, 1.0);
      expect(met.goalMet, isTrue);

      const empty = ExerciseSummary.empty();
      expect(empty.todayMinutes, 0);
      expect(empty.dailyGoalMinutes, 60);
      expect(empty.todayCalories, 0);
      expect(empty.todayCount, 0);
      expect(empty.weeklyTotalMinutes, 0);
      expect(empty.weeklySeries, isEmpty);
      expect(empty.progress, 0.0);
      expect(empty.goalMet, isFalse);
    });

    test('fromJson and toJson round-trip with weeklySeries', () {
      final summary = ExerciseSummary(
        todayMinutes: 42,
        dailyGoalMinutes: 60,
        todayCalories: 320,
        todayCount: 2,
        weeklyTotalMinutes: 72,
        weeklySeries: [
          ExerciseDailyPoint(
            date: DateTime(2026, 11, 30),
            dayLabel: 'M',
            totalMinutes: 30,
          ),
          ExerciseDailyPoint(
            date: DateTime(2026, 12, 1),
            dayLabel: 'T',
            totalMinutes: 42,
            isToday: true,
          ),
        ],
      );

      final parsed = ExerciseSummary.fromJson(summary.toJson());
      expect(parsed.todayMinutes, 42);
      expect(parsed.dailyGoalMinutes, 60);
      expect(parsed.todayCalories, 320);
      expect(parsed.weeklySeries, hasLength(2));
      expect(parsed.weeklySeries.last.isToday, isTrue);
      expect(parsed.weeklySeries.last.totalMinutes, 42);
    });
  });

  group('MockExerciseService', () {
    test(
        'computes 42 min / 320 kcal today, goal 60 (goalMet false), and 7-day weeklySeries with rest day',
        () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 12, 1, 19, 30),
      );

      final todayLogs = await service.getTodayLogs();
      expect(todayLogs, hasLength(2));
      expect(todayLogs.first.activity, 'Yoga');
      expect(todayLogs.last.activity, 'Walk');

      final recentLogs = await service.getRecentLogs();
      expect(recentLogs, hasLength(dummyExerciseJson.length));
      for (var i = 0; i < recentLogs.length - 1; i++) {
        expect(
          recentLogs[i].performedAt.isBefore(recentLogs[i + 1].performedAt),
          isFalse,
        );
      }

      final summary = await service.getSummary();
      expect(summary.todayMinutes, 42);
      expect(summary.dailyGoalMinutes, 60);
      expect(summary.todayCalories, 320);
      expect(summary.todayCount, 2);
      expect(summary.progress, closeTo(0.7, 0.0001));
      expect(summary.goalMet, isFalse);
      expect(summary.weeklyTotalMinutes, 212);

      expect(summary.weeklySeries, hasLength(7));
      expect(
        summary.weeklySeries.map((p) => p.totalMinutes).toList(),
        [30, 35, 45, 0, 35, 25, 42],
      );
      expect(summary.weeklySeries.where((p) => p.isToday), hasLength(1));
      expect(summary.weeklySeries.last.isToday, isTrue);
    });

    test(
        'seeded today workouts always occur at or before now (never future) even early in the day',
        () async {
      for (final now in [
        DateTime(2026, 12, 1, 8, 30),
        DateTime(2026, 12, 1, 0, 20),
        DateTime(2026, 12, 1, 14, 15),
      ]) {
        final service = MockExerciseService(
          simulatedDelay: Duration.zero,
          clock: () => now,
        );

        final todayLogs = await service.getTodayLogs();
        expect(todayLogs, hasLength(2));
        for (final log in todayLogs) {
          expect(
            log.performedAt.isAfter(now),
            isFalse,
            reason: 'Seeded workout ${log.activity} should not be after $now',
          );
          expect(log.performedAt.year, now.year);
          expect(log.performedAt.month, now.month);
          expect(log.performedAt.day, now.day);
        }

        final summary = await service.getSummary();
        expect(summary.todayMinutes, 42);
      }
    });

    test('addWorkout defaults performedAt to now and updates summary + goalMet',
        () async {
      final now = DateTime(2026, 12, 1, 20, 0);
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );

      final created = await service.addWorkout(
        activity: 'Run',
        durationMin: 20,
        calories: 210,
        intensity: 'High',
      );

      expect(created.id, greaterThan(8));
      expect(created.performedAt, now);

      final todayLogs = await service.getTodayLogs();
      expect(todayLogs, hasLength(3));
      expect(todayLogs.first.id, created.id);

      final summary = await service.getSummary();
      expect(summary.todayMinutes, 62);
      expect(summary.todayCalories, 530);
      expect(summary.todayCount, 3);
      expect(summary.goalMet, isTrue);
      expect(summary.progress, 1.0);
      expect(summary.weeklySeries.last.totalMinutes, 62);
    });

    test('deleteWorkout removes log and recomputes summary', () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 12, 1, 19, 30),
      );

      await service.deleteWorkout(7); // removes today's 30 min / 230 kcal Walk

      final todayLogs = await service.getTodayLogs();
      expect(todayLogs, hasLength(1));
      expect(todayLogs.first.id, 8);

      final summary = await service.getSummary();
      expect(summary.todayMinutes, 12);
      expect(summary.todayCalories, 90);
      expect(summary.todayCount, 1);
      expect(summary.weeklySeries.last.totalMinutes, 12);
    });

    test('empty initialLogs returns empty lists and zeroed summary', () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        initialLogs: const [],
      );

      expect(await service.getTodayLogs(), isEmpty);
      expect(await service.getRecentLogs(), isEmpty);

      final summary = await service.getSummary();
      expect(summary.todayMinutes, 0);
      expect(summary.dailyGoalMinutes, 60);
      expect(summary.todayCalories, 0);
      expect(summary.todayCount, 0);
      expect(summary.weeklyTotalMinutes, 0);
      expect(summary.weeklySeries, isEmpty);
      expect(summary.goalMet, isFalse);
    });

    test('simulateError throws ApiException across all operations', () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Simulated exercise service error',
      );

      await expectLater(
        service.getTodayLogs(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Simulated exercise service error',
          ),
        ),
      );
      await expectLater(
        service.getRecentLogs(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.getSummary(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.addWorkout(
          activity: 'Walk',
          durationMin: 20,
          intensity: 'Low',
        ),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.deleteWorkout(1),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('AppValidators.exercisePerformedAt', () {
    final now = DateTime.utc(2026, 12, 2, 14, 0, 0);

    test('accepts now and timestamps within the last 7 days', () {
      expect(AppValidators.exercisePerformedAt(now, now: now), isNull);
      expect(
        AppValidators.exercisePerformedAt(
          now.subtract(const Duration(days: 3)),
          now: now,
        ),
        isNull,
      );
      expect(
        AppValidators.exercisePerformedAt(
          now.subtract(const Duration(days: 7)),
          now: now,
        ),
        isNull,
      );
    });

    test('rejects future timestamps', () {
      expect(
        AppValidators.exercisePerformedAt(
          now.add(const Duration(minutes: 1)),
          now: now,
        ),
        AppValidators.exerciseFutureTimeError,
      );
      expect(
        AppValidators.exercisePerformedAt(
          now.add(const Duration(hours: 2)),
          now: now,
        ),
        AppValidators.exerciseFutureTimeError,
      );
    });

    test('rejects timestamps older than 7 days', () {
      expect(
        AppValidators.exercisePerformedAt(
          now.subtract(const Duration(days: 7, minutes: 1)),
          now: now,
        ),
        AppValidators.exerciseTooOldTimeError,
      );
      expect(
        AppValidators.exercisePerformedAt(
          now.subtract(const Duration(days: 8)),
          now: now,
        ),
        AppValidators.exerciseTooOldTimeError,
      );
    });
  });
}
