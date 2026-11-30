import '../core/dummy_data/dummy_glucose.dart';
import '../core/network/api_exception.dart';
import '../models/glucose_model.dart';
import 'glucose_service.dart';

/// Offline in-memory implementation of [GlucoseService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Initializes from [dummyGlucoseJson] via [GlucoseLog.fromJson] unless
///   [initialReadings] is supplied (e.g. `const []` to test empty states).
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockGlucoseService implements GlucoseService {
  MockGlucoseService({
    List<GlucoseLog>? initialReadings,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load glucose readings. Please try again.',
    this.targetMin = GlucoseTargetRange.defaultMin,
    this.targetMax = GlucoseTargetRange.defaultMax,
    DateTime Function()? clock,
  })  : _clock = clock,
        _store = initialReadings != null
            ? List<GlucoseLog>.of(initialReadings)
            : dummyGlucoseJson.map(GlucoseLog.fromJson).toList() {
    _nextId = _store.isEmpty
        ? 1
        : _store.map((r) => r.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  /// Lower bound of the informational target glucose range (mg/dL).
  final double targetMin;

  /// Upper bound of the informational target glucose range (mg/dL).
  final double targetMax;

  final DateTime Function()? _clock;
  final List<GlucoseLog> _store;
  late int _nextId;

  static const List<String> _weekdayLabels = <String>[
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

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

  @override
  Future<List<GlucoseLog>> getReadings() async {
    await _delayAndCheckError();
    final sorted = List<GlucoseLog>.of(_store)
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List<GlucoseLog>.unmodifiable(sorted);
  }

  @override
  Future<GlucoseLog> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
  }) async {
    await _delayAndCheckError();

    final trimmedNotes = notes?.trim();
    final log = GlucoseLog(
      id: _nextId++,
      userId: 'mock_user_1',
      measurementType: measurementType,
      glucoseValue: glucoseValue,
      notes: (trimmedNotes == null || trimmedNotes.isEmpty)
          ? null
          : trimmedNotes,
      status: GlucoseTargetRange.classify(
        glucoseValue,
        min: targetMin,
        max: targetMax,
      ),
      recordedAt: (recordedAt ?? (_clock ?? DateTime.now)()).toLocal(),
    );

    _store.add(log);
    return log;
  }

  @override
  Future<void> deleteReading(int id) async {
    await _delayAndCheckError();
    _store.removeWhere((reading) => reading.id == id);
  }

  @override
  Future<GlucoseSummary> getSummary({int days = 7}) async {
    await _delayAndCheckError();

    final effectiveDays = days < 1 ? 1 : days;
    if (_store.isEmpty) {
      return GlucoseSummary.empty(
        targetMin: targetMin,
        targetMax: targetMax,
      );
    }

    final now = (_clock ?? DateTime.now)().toLocal();
    final today = DateTime(now.year, now.month, now.day);
    final windowStartFromToday =
        today.subtract(Duration(days: effectiveDays - 1));

    // Anchor to today when readings exist within the recent window; otherwise
    // fall back to the latest reading's local date so static dummy data remains
    // populated on any calendar date.
    final hasRecentReading = _store.any((r) {
      final d = _dateOnly(r.recordedAt);
      return !d.isBefore(windowStartFromToday) && !d.isAfter(today);
    });

    final DateTime endDay;
    if (hasRecentReading) {
      endDay = today;
    } else {
      endDay = _store
          .map((r) => _dateOnly(r.recordedAt))
          .reduce((a, b) => a.isAfter(b) ? a : b);
    }

    final startDay = endDay.subtract(Duration(days: effectiveDays - 1));

    final windowReadings = _store.where((r) {
      final d = _dateOnly(r.recordedAt);
      return !d.isBefore(startDay) && !d.isAfter(endDay);
    }).toList(growable: false);

    if (windowReadings.isEmpty) {
      return GlucoseSummary.empty(
        targetMin: targetMin,
        targetMax: targetMax,
      );
    }

    var sum = 0.0;
    var lowCount = 0;
    var inRangeCount = 0;
    var highCount = 0;
    final byDate = <DateTime, List<double>>{};

    for (final reading in windowReadings) {
      final v = reading.glucoseValue;
      sum += v;
      if (v < targetMin) {
        lowCount++;
      } else if (v > targetMax) {
        highCount++;
      } else {
        inRangeCount++;
      }

      final dayKey = _dateOnly(reading.recordedAt);
      byDate.putIfAbsent(dayKey, () => <double>[]).add(v);
    }

    final dailySeries = List<GlucoseDailyPoint>.generate(
      effectiveDays,
      (index) {
        final date = startDay.add(Duration(days: index));
        final values = byDate[date];
        final dayLabel = _weekdayLabels[date.weekday - 1];

        if (values == null || values.isEmpty) {
          return GlucoseDailyPoint(
            date: date,
            dayLabel: dayLabel,
            averageGlucose: null,
            readingCount: 0,
          );
        }

        final dayAvg = values.reduce((a, b) => a + b) / values.length;
        return GlucoseDailyPoint(
          date: date,
          dayLabel: dayLabel,
          averageGlucose: dayAvg,
          readingCount: values.length,
        );
      },
      growable: false,
    );

    final total = windowReadings.length;
    final average = sum / total;
    final tirPercent = (inRangeCount / total) * 100.0;
    final readingsPerDay = total / effectiveDays;

    return GlucoseSummary(
      totalReadings: total,
      averageGlucose: average,
      timeInRangePercent: tirPercent,
      readingsPerDay: readingsPerDay,
      targetMin: targetMin,
      targetMax: targetMax,
      lowCount: lowCount,
      inRangeCount: inRangeCount,
      highCount: highCount,
      dailySeries: dailySeries,
    );
  }
}
