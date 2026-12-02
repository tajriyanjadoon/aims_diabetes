import '../core/dummy_data/dummy_exercise.dart';
import '../core/network/api_exception.dart';
import '../models/exercise_model.dart';
import 'exercise_service.dart';

/// Offline in-memory implementation of [ExerciseService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Initializes from [dummyExerciseJson] via [ExerciseLog.fromJson] unless
///   [initialLogs] is supplied (e.g. `const []` to test empty states).
/// - Dynamically computes today's totals and the 7-day weekly bar series from
///   the in-memory store.
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockExerciseService implements ExerciseService {
  MockExerciseService({
    List<ExerciseLog>? initialLogs,
    this.dailyGoalMinutes = ExerciseSummary.defaultDailyGoalMinutes,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load exercise data. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _store = initialLogs != null
            ? List<ExerciseLog>.of(initialLogs)
            : _seedRelativeLogs((clock ?? DateTime.now)().toLocal()) {
    _nextId = _store.isEmpty
        ? 1
        : _store.map((l) => l.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Daily active-minutes target (default `60`).
  final int dailyGoalMinutes;

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<ExerciseLog> _store;
  late int _nextId;

  static const List<String> _singleLetterWeekdays = <String>[
    'M',
    'T',
    'W',
    'T',
    'F',
    'S',
    'S',
  ];

  /// Parses [dummyExerciseJson] via [ExerciseLog.fromJson] and shifts each
  /// entry's date relative to [now]'s local calendar day so "Today" and the
  /// 7-day weekly window always reflect the seeded dataset on any date.
  ///
  /// Today's entries (`dayDelta == 0`) are placed in the recent past relative
  /// to [now] (clamped inside today's calendar day) so Today's activity never
  /// shows a future timestamp.
  static List<ExerciseLog> _seedRelativeLogs(DateTime now) {
    final parsed = dummyExerciseJson.map(ExerciseLog.fromJson).toList();
    if (parsed.isEmpty) return parsed;

    final anchorUtc = parsed
        .map((l) => l.performedAt.toUtc())
        .reduce((a, b) => a.isAfter(b) ? a : b);
    final anchorDay =
        DateTime.utc(anchorUtc.year, anchorUtc.month, anchorUtc.day);
    final todayLocal = DateTime(now.year, now.month, now.day);

    // Order today's seeded entries newest-first so we can assign increasing
    // past offsets while preserving their relative order (e.g. Yoga newer than Walk).
    final todayOriginals = parsed.where((log) {
      final utc = log.performedAt.toUtc();
      final logDay = DateTime.utc(utc.year, utc.month, utc.day);
      return anchorDay.difference(logDay).inDays == 0;
    }).toList()
      ..sort((a, b) => b.performedAt.compareTo(a.performedAt));

    final minutesSinceMidnight = now.hour * 60 + now.minute;
    final todayTimestamps = <int, DateTime>{};
    for (var i = 0; i < todayOriginals.length; i++) {
      final desiredAgo = 75 + i * 120; // ~1h15m ago, ~3h15m ago, ...
      final int offsetMin;
      if (minutesSinceMidnight == 0) {
        offsetMin = 0;
      } else if (desiredAgo <= minutesSinceMidnight) {
        offsetMin = desiredAgo;
      } else {
        final step = (minutesSinceMidnight / (todayOriginals.length + 1))
            .floor()
            .clamp(1, minutesSinceMidnight);
        offsetMin = (step * (i + 1)).clamp(0, minutesSinceMidnight);
      }
      final candidate = now.subtract(Duration(minutes: offsetMin));
      todayTimestamps[todayOriginals[i].id] = candidate.isBefore(todayLocal)
          ? todayLocal
          : DateTime(
              todayLocal.year,
              todayLocal.month,
              todayLocal.day,
              candidate.hour,
              candidate.minute,
            );
    }

    return parsed.map((log) {
      final utc = log.performedAt.toUtc();
      final logDay = DateTime.utc(utc.year, utc.month, utc.day);
      final dayDelta = anchorDay.difference(logDay).inDays;

      if (dayDelta == 0) {
        return ExerciseLog(
          id: log.id,
          userId: log.userId,
          activity: log.activity,
          durationMin: log.durationMin,
          calories: log.calories,
          intensity: log.intensity,
          performedAt: todayTimestamps[log.id] ?? now,
        );
      }

      final shiftedDay = todayLocal.subtract(Duration(days: dayDelta));
      return ExerciseLog(
        id: log.id,
        userId: log.userId,
        activity: log.activity,
        durationMin: log.durationMin,
        calories: log.calories,
        intensity: log.intensity,
        performedAt: DateTime(
          shiftedDay.year,
          shiftedDay.month,
          shiftedDay.day,
          utc.hour,
          utc.minute,
          utc.second,
        ),
      );
    }).toList();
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
  Future<List<ExerciseLog>> getTodayLogs() async {
    await _delayAndCheckError();
    final today = (_clock ?? DateTime.now)().toLocal();
    final todayLogs = _store
        .where((log) => _isSameLocalDay(log.performedAt, today))
        .toList()
      ..sort((a, b) => b.performedAt.compareTo(a.performedAt));
    return List<ExerciseLog>.unmodifiable(todayLogs);
  }

  @override
  Future<List<ExerciseLog>> getRecentLogs() async {
    await _delayAndCheckError();
    final sorted = List<ExerciseLog>.of(_store)
      ..sort((a, b) => b.performedAt.compareTo(a.performedAt));
    return List<ExerciseLog>.unmodifiable(sorted);
  }

  @override
  Future<ExerciseLog> addWorkout({
    required String activity,
    required int durationMin,
    int? calories,
    required String intensity,
    DateTime? performedAt,
  }) async {
    await _delayAndCheckError();

    final log = ExerciseLog(
      id: _nextId++,
      userId: 'mock_user_1',
      activity: activity.trim(),
      durationMin: durationMin,
      calories: calories,
      intensity: intensity,
      performedAt: (performedAt ?? (_clock ?? DateTime.now)()).toLocal(),
    );

    _store.add(log);
    return log;
  }

  @override
  Future<void> deleteWorkout(int id) async {
    await _delayAndCheckError();
    _store.removeWhere((log) => log.id == id);
  }

  @override
  Future<ExerciseSummary> getSummary() async {
    await _delayAndCheckError();

    if (_store.isEmpty) {
      return ExerciseSummary.empty(dailyGoalMinutes: dailyGoalMinutes);
    }

    final now = (_clock ?? DateTime.now)().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final startDay = today.subtract(const Duration(days: 6));

    var todayMinutes = 0;
    var todayCalories = 0;
    var todayCount = 0;
    var weeklyTotalMinutes = 0;
    final minutesByDate = <DateTime, int>{};

    for (final log in _store) {
      final day = _dateOnly(log.performedAt);

      if (day == today) {
        todayMinutes += log.durationMin;
        todayCalories += log.calories ?? 0;
        todayCount++;
      }

      if (!day.isBefore(startDay) && !day.isAfter(today)) {
        weeklyTotalMinutes += log.durationMin;
        minutesByDate[day] = (minutesByDate[day] ?? 0) + log.durationMin;
      }
    }

    final weeklySeries = List<ExerciseDailyPoint>.generate(
      7,
      (index) {
        final date = startDay.add(Duration(days: index));
        return ExerciseDailyPoint(
          date: date,
          dayLabel: _singleLetterWeekdays[date.weekday - 1],
          totalMinutes: minutesByDate[date] ?? 0,
          isToday: date == today,
        );
      },
      growable: false,
    );

    return ExerciseSummary(
      todayMinutes: todayMinutes,
      dailyGoalMinutes: dailyGoalMinutes,
      todayCalories: todayCalories,
      todayCount: todayCount,
      weeklyTotalMinutes: weeklyTotalMinutes,
      weeklySeries: weeklySeries,
    );
  }
}
