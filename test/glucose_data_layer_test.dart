import 'package:aims_diabetes/core/dummy_data/dummy_glucose.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/glucose_model.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('GlucoseTargetRange', () {
    test('classifies values strictly against 70–140 mg/dL target band', () {
      expect(GlucoseTargetRange.classify(69.9), 'Low');
      expect(GlucoseTargetRange.classify(70.0), 'In range');
      expect(GlucoseTargetRange.classify(112.0), 'In range');
      expect(GlucoseTargetRange.classify(140.0), 'In range');
      expect(GlucoseTargetRange.classify(140.1), 'High');
    });
  });

  group('GlucoseLog model', () {
    test('fromJson parses backend example with decimal value and UTC without Z',
        () {
      final log = GlucoseLog.fromJson({
        'id': 14,
        'user_id': 'default_user',
        'measurement_type': 'Fasting',
        'glucose_value': 118.5,
        'notes': 'Before morning walk',
        'recorded_at': '2026-10-22T20:15:00',
      });

      expect(log.id, 14);
      expect(log.userId, 'default_user');
      expect(log.measurementType, 'Fasting');
      expect(log.glucoseValue, 118.5);
      expect(log.notes, 'Before morning walk');
      expect(log.status, 'In range');
      expect(
        log.recordedAt.toUtc(),
        DateTime.utc(2026, 10, 22, 20, 15, 0),
      );
    });

    test('fromJson handles integer glucose_value, null notes, and status derivation',
        () {
      final highLog = GlucoseLog.fromJson({
        'id': 2,
        'user_id': 'u1',
        'measurement_type': 'After meal',
        'glucose_value': 155,
        'notes': null,
        'recorded_at': '2026-11-30T12:00:00Z',
      });

      expect(highLog.glucoseValue, 155.0);
      expect(highLog.notes, isNull);
      expect(highLog.status, 'High');

      final lowLog = GlucoseLog.fromJson({
        'id': 3,
        'user_id': 'u1',
        'measurement_type': 'Fasting',
        'glucose_value': 62,
        'recorded_at': '2026-11-30T07:00:00Z',
      });
      expect(lowLog.status, 'Low');
    });

    test('toJson serializes create payload and omits blank or null notes', () {
      final recorded = DateTime.utc(2026, 11, 30, 8, 30).toLocal();
      final withNote = GlucoseLog(
        id: 1,
        userId: 'u1',
        measurementType: 'Fasting',
        glucoseValue: 112.0,
        notes: '  Morning check  ',
        status: 'In range',
        recordedAt: recorded,
      );

      final jsonWithNote = withNote.toJson();
      expect(jsonWithNote['measurement_type'], 'Fasting');
      expect(jsonWithNote['glucose_value'], 112.0);
      expect(jsonWithNote['notes'], 'Morning check');
      expect(jsonWithNote['recorded_at'], '2026-11-30T08:30:00.000Z');
      expect(jsonWithNote.containsKey('id'), isFalse);

      final withoutNote = GlucoseLog(
        id: 2,
        userId: 'u1',
        measurementType: 'Bedtime',
        glucoseValue: 108.0,
        notes: '   ',
        status: 'In range',
        recordedAt: recorded,
      );
      expect(withoutNote.toJson().containsKey('notes'), isFalse);
    });
  });

  group('GlucoseSummary model', () {
    test('fromJson and toJson round-trip with gap days in dailySeries', () {
      final summary = GlucoseSummary(
        totalReadings: 2,
        averageGlucose: 115.0,
        timeInRangePercent: 100.0,
        readingsPerDay: 2 / 7,
        inRangeCount: 2,
        dailySeries: [
          GlucoseDailyPoint(
            date: DateTime(2026, 11, 24),
            dayLabel: 'Tue',
            averageGlucose: 110.0,
            readingCount: 1,
          ),
          GlucoseDailyPoint(
            date: DateTime(2026, 11, 25),
            dayLabel: 'Wed',
            averageGlucose: null,
            readingCount: 0,
          ),
        ],
      );

      final parsed = GlucoseSummary.fromJson(summary.toJson());
      expect(parsed.totalReadings, 2);
      expect(parsed.averageGlucose, 115.0);
      expect(parsed.timeInRangePercent, 100.0);
      expect(parsed.dailySeries, hasLength(2));
      expect(parsed.dailySeries[0].hasReadings, isTrue);
      expect(parsed.dailySeries[0].averageGlucose, 110.0);
      expect(parsed.dailySeries[1].hasReadings, isFalse);
      expect(parsed.dailySeries[1].averageGlucose, isNull);
    });
  });

  group('MockGlucoseService', () {
    test('returns dummy readings sorted newest-first matching Figma latest value',
        () async {
      final service = MockGlucoseService(simulatedDelay: Duration.zero);
      final readings = await service.getReadings();

      expect(readings, hasLength(dummyGlucoseJson.length));
      expect(readings.first.glucoseValue, 112.0);
      expect(readings.first.measurementType, 'Fasting');

      for (var i = 0; i < readings.length - 1; i++) {
        expect(
          readings[i].recordedAt.isBefore(readings[i + 1].recordedAt),
          isFalse,
        );
      }
    });

    test('computes 7-day summary matching Figma headline metrics and daily series',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
      );

      final summary = await service.getSummary(days: 7);

      expect(summary.totalReadings, 28);
      expect(summary.averageGlucose, closeTo(118.0, 0.01));
      expect(summary.timeInRangePercent, closeTo(85.71, 0.05));
      expect(summary.readingsPerDay, closeTo(4.0, 0.01));
      expect(summary.targetMin, 70.0);
      expect(summary.targetMax, 140.0);
      expect(summary.lowCount, 0);
      expect(summary.inRangeCount, 24);
      expect(summary.highCount, 4);

      expect(summary.dailySeries, hasLength(7));
      final averages =
          summary.dailySeries.map((p) => p.averageGlucose).toList();
      expect(averages, [117.0, 120.0, 112.5, 126.0, 120.0, 114.0, 116.5]);

      for (var i = 0; i < summary.dailySeries.length - 1; i++) {
        expect(
          summary.dailySeries[i].date
              .isBefore(summary.dailySeries[i + 1].date),
          isTrue,
        );
      }
    });

    test(
      'seeded today readings always occur at or before now (never future) with 112 Fasting latest',
      () async {
        for (final now in [
          DateTime(2026, 12, 2, 8, 30),
          DateTime(2026, 12, 2, 0, 20),
          DateTime(2026, 12, 2, 18, 0),
        ]) {
          final service = MockGlucoseService(
            simulatedDelay: Duration.zero,
            clock: () => now,
          );

          final readings = await service.getReadings();
          expect(readings.first.glucoseValue, 112.0);
          expect(readings.first.measurementType, 'Fasting');

          final todayReadings = readings
              .where(
                (r) =>
                    r.recordedAt.year == now.year &&
                    r.recordedAt.month == now.month &&
                    r.recordedAt.day == now.day,
              )
              .toList();
          expect(todayReadings, hasLength(4));
          for (final r in todayReadings) {
            expect(
              r.recordedAt.isAfter(now),
              isFalse,
              reason: 'Seeded glucose reading ${r.id} should not be after $now',
            );
          }

          final summary = await service.getSummary(days: 7);
          expect(summary.averageGlucose, closeTo(118.0, 0.01));
          expect(summary.timeInRangePercent, closeTo(85.71, 0.05));
        }
      },
    );

    test('addReading persists newest-first, classifies status, and updates summary',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 21, 0),
      );

      final created = await service.addReading(
        measurementType: 'After meal',
        glucoseValue: 160.0,
        notes: '  After dinner  ',
        recordedAt: DateTime(2026, 11, 30, 20, 45),
      );

      expect(created.id, greaterThan(28));
      expect(created.status, 'High');
      expect(created.notes, 'After dinner');

      final readings = await service.getReadings();
      expect(readings, hasLength(29));
      expect(readings.first.id, created.id);

      final summary = await service.getSummary(days: 7);
      expect(summary.totalReadings, 29);
      expect(summary.highCount, 5);
      expect(summary.averageGlucose, closeTo((3304.0 + 160.0) / 29, 0.01));
    });

    test('deleteReading removes reading and recomputes summary', () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
      );

      await service.deleteReading(27); // removes the 145.0 High reading

      final readings = await service.getReadings();
      expect(readings, hasLength(27));
      expect(readings.any((r) => r.id == 27), isFalse);

      final summary = await service.getSummary(days: 7);
      expect(summary.totalReadings, 27);
      expect(summary.highCount, 3);
      expect(summary.averageGlucose, closeTo((3304.0 - 145.0) / 27, 0.01));
    });

    test('handles days with no readings safely as null gaps in 7-day series',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 18, 0),
        initialReadings: [
          GlucoseLog(
            id: 1,
            userId: 'u1',
            measurementType: 'Fasting',
            glucoseValue: 100.0,
            status: 'In range',
            recordedAt: DateTime(2026, 11, 24, 8, 0),
          ),
          GlucoseLog(
            id: 2,
            userId: 'u1',
            measurementType: 'After meal',
            glucoseValue: 130.0,
            status: 'In range',
            recordedAt: DateTime(2026, 11, 30, 12, 0),
          ),
        ],
      );

      final summary = await service.getSummary(days: 7);
      expect(summary.totalReadings, 2);
      expect(summary.dailySeries, hasLength(7));
      expect(summary.dailySeries.first.averageGlucose, 100.0);
      expect(summary.dailySeries.last.averageGlucose, 130.0);

      // Middle 5 days have no readings -> null average, 0 count, no crash.
      for (var i = 1; i < 6; i++) {
        expect(summary.dailySeries[i].averageGlucose, isNull);
        expect(summary.dailySeries[i].readingCount, 0);
        expect(summary.dailySeries[i].hasReadings, isFalse);
      }
    });

    test('empty initialReadings returns empty list and zeroed summary',
        () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        initialReadings: const [],
      );

      expect(await service.getReadings(), isEmpty);

      final summary = await service.getSummary(days: 7);
      expect(summary.totalReadings, 0);
      expect(summary.averageGlucose, 0.0);
      expect(summary.timeInRangePercent, 0.0);
      expect(summary.readingsPerDay, 0.0);
      expect(summary.lowCount, 0);
      expect(summary.inRangeCount, 0);
      expect(summary.highCount, 0);
      expect(summary.dailySeries, isEmpty);
    });

    test('simulateError throws ApiException across all operations', () async {
      final service = MockGlucoseService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Simulated glucose service failure',
      );

      await expectLater(
        service.getReadings(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Simulated glucose service failure',
          ),
        ),
      );
      await expectLater(
        service.getSummary(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.addReading(measurementType: 'Fasting', glucoseValue: 110.0),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.deleteReading(1),
        throwsA(isA<ApiException>()),
      );
    });
  });
}
