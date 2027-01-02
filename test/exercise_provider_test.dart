import 'dart:async';

import 'package:aims_diabetes/models/exercise_model.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/services/exercise_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingExerciseService implements ExerciseService {
  _CountingExerciseService(this._delegate, {this.gate});

  final MockExerciseService _delegate;
  final Completer<void>? gate;

  int getTodayLogsCalls = 0;
  int getSummaryCalls = 0;

  @override
  Future<List<ExerciseLog>> getTodayLogs() async {
    getTodayLogsCalls++;
    if (gate != null) await gate!.future;
    return _delegate.getTodayLogs();
  }

  @override
  Future<List<ExerciseLog>> getRecentLogs() => _delegate.getRecentLogs();

  @override
  Future<ExerciseLog> addWorkout({
    required String activity,
    required int durationMin,
    int? calories,
    required String intensity,
    DateTime? performedAt,
  }) {
    return _delegate.addWorkout(
      activity: activity,
      durationMin: durationMin,
      calories: calories,
      intensity: intensity,
      performedAt: performedAt,
    );
  }

  @override
  Future<void> deleteWorkout(int id) => _delegate.deleteWorkout(id);

  @override
  Future<ExerciseSummary> getSummary() {
    getSummaryCalls++;
    return _delegate.getSummary();
  }
}

void main() {
  group('ExerciseProvider', () {
    test(
        'initial load populates todayLogs, summary, weeklySeries, progress, and hasLoaded',
        () async {
      final service = MockExerciseService(simulatedDelay: Duration.zero);
      final provider = ExerciseProvider(service);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.latestLog, isNull);
      expect(provider.progress, 0.0);
      expect(provider.goalMet, isFalse);
      expect(provider.errorMessage, isNull);

      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.isEmpty, isFalse);
      expect(provider.todayLogs, hasLength(2));
      expect(provider.summary.todayMinutes, 42);
      expect(provider.summary.todayCalories, 320);
      expect(provider.summary.dailyGoalMinutes, 60);
      expect(provider.progress, closeTo(0.7, 0.0001));
      expect(provider.goalMet, isFalse);
      expect(provider.weeklySeries, hasLength(7));
      expect(provider.weeklySeries.last.isToday, isTrue);
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('simulateError sets errorMessage without crashing', () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Mock exercise load failure',
      );
      final provider = ExerciseProvider(service);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, 'Mock exercise load failure');
      expect(provider.todayLogs, isEmpty);
      expect(provider.latestLog, isNull);
      expect(provider.summary.todayMinutes, 0);
    });

    test(
        'addWorkout toggles isSaving, crosses daily goal, and refreshes logs + summary',
        () async {
      final service = MockExerciseService(simulatedDelay: Duration.zero);
      final provider = ExerciseProvider(service);
      await provider.loadToday();

      final savingStates = <bool>[];
      provider.addListener(() => savingStates.add(provider.isSaving));

      final ok = await provider.addWorkout(
        activity: 'Run',
        durationMin: 20,
        calories: 210,
        intensity: 'High',
      );

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(savingStates, contains(true));
      expect(provider.errorMessage, isNull);
      expect(provider.todayLogs, hasLength(3));
      expect(provider.summary.todayMinutes, 62);
      expect(provider.summary.todayCalories, 530);
      expect(provider.goalMet, isTrue);
      expect(provider.progress, 1.0);
      expect(provider.weeklySeries.last.totalMinutes, 62);
    });

    test('addWorkout surfaces ApiException message and returns false on error',
        () async {
      final service = MockExerciseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Unable to save workout',
      );
      final provider = ExerciseProvider(service);

      final ok = await provider.addWorkout(
        activity: 'Walk',
        durationMin: 20,
        intensity: 'Low',
      );

      expect(ok, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, 'Unable to save workout');
    });

    test('deleteWorkout removes workout and refreshes todayLogs + summary',
        () async {
      final service = MockExerciseService(simulatedDelay: Duration.zero);
      final provider = ExerciseProvider(service);
      await provider.loadToday();

      final ok = await provider.deleteWorkout(7); // removes today's 30 min Walk

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.todayLogs, hasLength(1));
      expect(provider.todayLogs.any((l) => l.id == 7), isFalse);
      expect(provider.summary.todayMinutes, 12);
      expect(provider.summary.todayCalories, 90);
      expect(provider.weeklySeries.last.totalMinutes, 12);
    });

    test('clear resets all cached state for logout', () async {
      final service = MockExerciseService(simulatedDelay: Duration.zero);
      final provider = ExerciseProvider(service);
      await provider.loadToday();
      expect(provider.todayLogs, isNotEmpty);

      provider.clear();

      expect(provider.isLoading, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.todayLogs, isEmpty);
      expect(provider.latestLog, isNull);
      expect(provider.summary.todayMinutes, 0);
      expect(provider.weeklySeries, isEmpty);
      expect(provider.progress, 0.0);
      expect(provider.goalMet, isFalse);
    });

    test('duplicate-request guard prevents concurrent and redundant loads',
        () async {
      final gate = Completer<void>();
      final spy = _CountingExerciseService(
        MockExerciseService(simulatedDelay: Duration.zero),
        gate: gate,
      );
      final provider = ExerciseProvider(spy);

      final firstCall = provider.loadToday();
      final secondCall = provider.loadToday();
      expect(provider.isLoading, isTrue);

      gate.complete();
      await Future.wait([firstCall, secondCall]);

      expect(spy.getTodayLogsCalls, 1);
      expect(spy.getSummaryCalls, 1);

      // Redundant call without refresh: true is skipped.
      await provider.loadToday();
      expect(spy.getTodayLogsCalls, 1);
      expect(spy.getSummaryCalls, 1);

      // Explicit refresh: true reloads.
      await provider.loadToday(refresh: true);
      expect(spy.getTodayLogsCalls, 2);
      expect(spy.getSummaryCalls, 2);
    });
  });
}
