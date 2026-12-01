import '../core/dummy_data/dummy_water.dart';
import '../core/network/api_exception.dart';
import '../models/water_model.dart';
import 'water_service.dart';

/// Offline in-memory implementation of [WaterService] for local development
/// and testing.
///
/// - Makes zero HTTP calls and never imports or invokes `ApiClient` or `dio`.
/// - Initializes from [dummyWaterJson] via [WaterLog.fromJson] unless
///   [initialLogs] is supplied (e.g. `const []` to test empty states).
/// - Scopes [getTodayLogs] and [getDailySummary] strictly to today's local date.
/// - Supports configurable [simulatedDelay] and [simulateError] flags for
///   exercising loading skeletons and error states.
class MockWaterService implements WaterService {
  MockWaterService({
    List<WaterLog>? initialLogs,
    this.goalMl = WaterDailySummary.defaultGoalMl,
    this.simulatedDelay = const Duration(milliseconds: 400),
    this.simulateError = false,
    this.simulatedErrorMessage =
        'Unable to load water intake data. Please try again.',
    DateTime Function()? clock,
  })  : _clock = clock,
        _store = initialLogs != null
            ? List<WaterLog>.of(initialLogs)
            : _seedTodayLogs((clock ?? DateTime.now)().toLocal()) {
    _nextId = _store.isEmpty
        ? 1
        : _store.map((l) => l.id).reduce((a, b) => a > b ? a : b) + 1;
  }

  /// Daily hydration goal in milliliters (default `2000`).
  final int goalMl;

  /// Artificial latency to exercise loading states in the UI.
  final Duration simulatedDelay;

  /// When `true`, all service operations throw an [ApiException].
  final bool simulateError;

  /// Error message used when [simulateError] is enabled.
  final String simulatedErrorMessage;

  final DateTime Function()? _clock;
  final List<WaterLog> _store;
  late int _nextId;

  /// Parses [dummyWaterJson] via [WaterLog.fromJson] and anchors each seed
  /// entry to [now]'s local calendar day while preserving its time-of-day.
  static List<WaterLog> _seedTodayLogs(DateTime now) {
    return dummyWaterJson.map((json) {
      final parsed = WaterLog.fromJson(json);
      final utc = parsed.recordedAt.toUtc();
      return WaterLog(
        id: parsed.id,
        userId: parsed.userId,
        amountMl: parsed.amountMl,
        recordedAt: DateTime(
          now.year,
          now.month,
          now.day,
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

  bool _isSameLocalDay(DateTime a, DateTime b) {
    final la = a.toLocal();
    final lb = b.toLocal();
    return la.year == lb.year && la.month == lb.month && la.day == lb.day;
  }

  List<WaterLog> _todayLogsUnsorted() {
    final today = (_clock ?? DateTime.now)().toLocal();
    return _store
        .where((log) => _isSameLocalDay(log.recordedAt, today))
        .toList(growable: false);
  }

  @override
  Future<List<WaterLog>> getTodayLogs() async {
    await _delayAndCheckError();
    final todayLogs = List<WaterLog>.of(_todayLogsUnsorted())
      ..sort((a, b) => b.recordedAt.compareTo(a.recordedAt));
    return List<WaterLog>.unmodifiable(todayLogs);
  }

  @override
  Future<WaterLog> addWater({
    required int amountMl,
    DateTime? recordedAt,
  }) async {
    await _delayAndCheckError();

    final log = WaterLog(
      id: _nextId++,
      userId: 'mock_user_1',
      amountMl: amountMl,
      recordedAt: (recordedAt ?? (_clock ?? DateTime.now)()).toLocal(),
    );

    _store.add(log);
    return log;
  }

  @override
  Future<void> deleteWater(int id) async {
    await _delayAndCheckError();
    _store.removeWhere((log) => log.id == id);
  }

  @override
  Future<WaterDailySummary> getDailySummary() async {
    await _delayAndCheckError();

    final todayLogs = _todayLogsUnsorted();
    if (todayLogs.isEmpty) {
      return WaterDailySummary.empty(goalMl: goalMl);
    }

    var totalMl = 0;
    for (final log in todayLogs) {
      totalMl += log.amountMl;
    }

    return WaterDailySummary(
      totalMl: totalMl,
      goalMl: goalMl,
      logsCount: todayLogs.length,
    );
  }
}
