import 'dart:async';

import 'package:aims_diabetes/models/water_model.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:aims_diabetes/services/water_service.dart';
import 'package:flutter_test/flutter_test.dart';

class _CountingWaterService implements WaterService {
  _CountingWaterService(this._delegate, {this.gate});

  final MockWaterService _delegate;
  final Completer<void>? gate;

  int getTodayLogsCalls = 0;
  int getDailySummaryCalls = 0;

  @override
  Future<List<WaterLog>> getTodayLogs() async {
    getTodayLogsCalls++;
    if (gate != null) await gate!.future;
    return _delegate.getTodayLogs();
  }

  @override
  Future<List<WaterLog>> getRecentLogs() => _delegate.getRecentLogs();

  @override
  Future<WaterLog> addWater({required int amountMl, DateTime? recordedAt}) {
    return _delegate.addWater(amountMl: amountMl, recordedAt: recordedAt);
  }

  @override
  Future<void> deleteWater(int id) => _delegate.deleteWater(id);

  @override
  Future<WaterDailySummary> getDailySummary() {
    getDailySummaryCalls++;
    return _delegate.getDailySummary();
  }
}

void main() {
  group('WaterProvider', () {
    test('initial load populates todayLogs, summary, latestLog, progress, and hasLoaded',
        () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 14, 0),
      );
      final provider = WaterProvider(service);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.latestLog, isNull);
      expect(provider.progress, 0.0);
      expect(provider.errorMessage, isNull);

      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.isEmpty, isFalse);
      expect(provider.todayLogs, hasLength(4));
      expect(provider.latestLog?.amountMl, 250);
      expect(provider.summary.totalMl, 1200);
      expect(provider.summary.goalMl, 2000);
      expect(provider.summary.logsCount, 4);
      expect(provider.progress, closeTo(0.6, 0.0001));
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('simulateError sets errorMessage without crashing', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Mock water load failure',
      );
      final provider = WaterProvider(service);

      await provider.loadToday();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, 'Mock water load failure');
      expect(provider.todayLogs, isEmpty);
      expect(provider.latestLog, isNull);
      expect(provider.summary.totalMl, 0);
    });

    test('addWater toggles isSaving, returns true, and refreshes logs + summary',
        () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 15, 0),
      );
      final provider = WaterProvider(service);
      await provider.loadToday();

      final savingStates = <bool>[];
      provider.addListener(() => savingStates.add(provider.isSaving));

      final ok = await provider.addWater(500);

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(savingStates, contains(true));
      expect(provider.errorMessage, isNull);
      expect(provider.todayLogs, hasLength(5));
      expect(provider.latestLog?.amountMl, 500);
      expect(provider.summary.totalMl, 1700);
      expect(provider.summary.logsCount, 5);
      expect(provider.progress, closeTo(0.85, 0.0001));
    });

    test('addWater surfaces ApiException message and returns false on error',
        () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Unable to log water',
      );
      final provider = WaterProvider(service);

      final ok = await provider.addWater(250);

      expect(ok, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, 'Unable to log water');
    });

    test('deleteWater removes log and refreshes todayLogs + summary', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 14, 0),
      );
      final provider = WaterProvider(service);
      await provider.loadToday();

      final ok = await provider.deleteWater(3); // removes 500 mL log

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.todayLogs, hasLength(3));
      expect(provider.todayLogs.any((l) => l.id == 3), isFalse);
      expect(provider.summary.totalMl, 700);
      expect(provider.summary.logsCount, 3);
    });

    test('clear resets all cached state for logout', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 14, 0),
      );
      final provider = WaterProvider(service);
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
      expect(provider.summary.totalMl, 0);
      expect(provider.progress, 0.0);
    });

    test('duplicate-request guard prevents concurrent and redundant loads',
        () async {
      final gate = Completer<void>();
      final spy = _CountingWaterService(
        MockWaterService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 14, 0),
        ),
        gate: gate,
      );
      final provider = WaterProvider(spy);

      final firstCall = provider.loadToday();
      final secondCall = provider.loadToday();
      expect(provider.isLoading, isTrue);

      gate.complete();
      await Future.wait([firstCall, secondCall]);

      expect(spy.getTodayLogsCalls, 1);
      expect(spy.getDailySummaryCalls, 1);

      // Subsequent call without refresh: true is skipped.
      await provider.loadToday();
      expect(spy.getTodayLogsCalls, 1);
      expect(spy.getDailySummaryCalls, 1);

      // Explicit refresh: true reloads.
      await provider.loadToday(refresh: true);
      expect(spy.getTodayLogsCalls, 2);
      expect(spy.getDailySummaryCalls, 2);
    });
  });
}
