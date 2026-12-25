import 'dart:async';

import 'package:aims_diabetes/models/glucose_model.dart';
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/services/glucose_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:flutter_test/flutter_test.dart';

/// Spy wrapper around [MockGlucoseService] to count invocations and control
/// completion timing for duplicate-request guard tests.
class _CountingGlucoseService implements GlucoseService {
  _CountingGlucoseService(this._delegate, {this.gate});

  final MockGlucoseService _delegate;
  final Completer<void>? gate;

  int getReadingsCalls = 0;
  int getSummaryCalls = 0;

  @override
  Future<List<GlucoseLog>> getReadings() async {
    getReadingsCalls++;
    if (gate != null) await gate!.future;
    return _delegate.getReadings();
  }

  @override
  Future<GlucoseLog> addReading({
    required String measurementType,
    required double glucoseValue,
    String? notes,
    DateTime? recordedAt,
  }) {
    return _delegate.addReading(
      measurementType: measurementType,
      glucoseValue: glucoseValue,
      notes: notes,
      recordedAt: recordedAt,
    );
  }

  @override
  Future<void> deleteReading(int id) => _delegate.deleteReading(id);

  @override
  Future<GlucoseSummary> getSummary({int days = 7}) {
    getSummaryCalls++;
    return _delegate.getSummary(days: days);
  }
}

void main() {
  group('GlucoseProvider', () {
    test('initial load populates readings, summary, latestReading, and hasLoaded',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
      );
      final provider = GlucoseProvider(service);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.latestReading, isNull);
      expect(provider.errorMessage, isNull);

      var notifications = 0;
      provider.addListener(() => notifications++);

      await provider.loadReadings();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.isEmpty, isFalse);
      expect(provider.readings, hasLength(28));
      expect(provider.latestReading?.glucoseValue, 112.0);
      expect(provider.summary.averageGlucose, closeTo(118.0, 0.01));
      expect(provider.summary.timeInRangePercent, closeTo(85.71, 0.05));
      expect(provider.summary.readingsPerDay, closeTo(4.0, 0.01));
      expect(provider.dailySeries, hasLength(7));
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('simulateError sets errorMessage without crashing', () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Mock glucose load failure',
      );
      final provider = GlucoseProvider(service);

      await provider.loadReadings();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.errorMessage, 'Mock glucose load failure');
      expect(provider.readings, isEmpty);
      expect(provider.latestReading, isNull);
      expect(provider.summary.totalReadings, 0);
    });

    test('addReading toggles isSaving, returns true, and refreshes readings + summary',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 21, 0),
      );
      final provider = GlucoseProvider(service);
      await provider.loadReadings();

      final savingStates = <bool>[];
      provider.addListener(() => savingStates.add(provider.isSaving));

      final ok = await provider.addReading(
        measurementType: 'After meal',
        glucoseValue: 158.0,
        notes: 'After dinner',
        recordedAt: DateTime(2026, 11, 30, 20, 45),
      );

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(savingStates, contains(true));
      expect(provider.errorMessage, isNull);
      expect(provider.readings, hasLength(29));
      expect(provider.latestReading?.glucoseValue, 158.0);
      expect(provider.latestReading?.status, 'High');
      expect(provider.summary.totalReadings, 29);
      expect(provider.summary.highCount, 5);
    });

    test('addReading surfaces ApiException message and returns false on error',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Unable to save reading',
      );
      final provider = GlucoseProvider(service);

      final ok = await provider.addReading(
        measurementType: 'Fasting',
        glucoseValue: 110.0,
      );

      expect(ok, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, 'Unable to save reading');
    });

    test('deleteReading removes item and refreshes readings + summary',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
      );
      final provider = GlucoseProvider(service);
      await provider.loadReadings();

      final ok = await provider.deleteReading(27);

      expect(ok, isTrue);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.readings, hasLength(27));
      expect(provider.readings.any((r) => r.id == 27), isFalse);
      expect(provider.summary.totalReadings, 27);
      expect(provider.summary.highCount, 3);
    });

    test('clear resets all cached state for logout', () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
      );
      final provider = GlucoseProvider(service);
      await provider.loadReadings();
      expect(provider.readings, isNotEmpty);

      provider.clear();

      expect(provider.isLoading, isFalse);
      expect(provider.isSaving, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isEmpty, isTrue);
      expect(provider.readings, isEmpty);
      expect(provider.latestReading, isNull);
      expect(provider.summary.totalReadings, 0);
      expect(provider.dailySeries, isEmpty);
    });

    test('duplicate-request guard prevents concurrent and redundant loads',
        () async {
      final gate = Completer<void>();
      final spy = _CountingGlucoseService(
        MockGlucoseService(
          simulatedDelay: Duration.zero,
          clock: () => DateTime(2026, 11, 30, 18, 0),
        ),
        gate: gate,
      );
      final provider = GlucoseProvider(spy);

      // Fire two overlapping loadReadings() calls before the first finishes.
      final firstCall = provider.loadReadings();
      final secondCall = provider.loadReadings();
      expect(provider.isLoading, isTrue);

      gate.complete();
      await Future.wait([firstCall, secondCall]);

      expect(spy.getReadingsCalls, 1);
      expect(spy.getSummaryCalls, 1);

      // Calling loadReadings() again without refresh: true is skipped.
      await provider.loadReadings();
      expect(spy.getReadingsCalls, 1);
      expect(spy.getSummaryCalls, 1);

      // Explicit refresh: true forces a fresh load.
      await provider.loadReadings(refresh: true);
      expect(spy.getReadingsCalls, 2);
      expect(spy.getSummaryCalls, 2);
    });
  });
}
