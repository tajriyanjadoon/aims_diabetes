import 'package:aims_diabetes/core/dummy_data/dummy_water.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/utils/validators.dart';
import 'package:aims_diabetes/models/water_model.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('WaterLog model', () {
    test('fromJson parses backend payload with UTC timestamp (with and without Z)',
        () {
      final logNoZ = WaterLog.fromJson({
        'id': 10,
        'user_id': 'user_42',
        'amount_ml': 250,
        'recorded_at': '2026-11-30T10:15:00',
      });

      expect(logNoZ.id, 10);
      expect(logNoZ.userId, 'user_42');
      expect(logNoZ.amountMl, 250);
      expect(
        logNoZ.recordedAt.toUtc(),
        DateTime.utc(2026, 11, 30, 10, 15, 0),
      );

      final logWithZ = WaterLog.fromJson({
        'id': 11,
        'user_id': 'user_42',
        'amount_ml': 500.0,
        'recorded_at': '2026-11-30T09:00:00Z',
      });
      expect(logWithZ.amountMl, 500);
      expect(
        logWithZ.recordedAt.toUtc(),
        DateTime.utc(2026, 11, 30, 9, 0, 0),
      );
    });

    test('toJson serializes create payload with snake_case keys', () {
      final recorded = DateTime.utc(2026, 11, 30, 8, 0).toLocal();
      final log = WaterLog(
        id: 1,
        userId: 'u1',
        amountMl: 350,
        recordedAt: recorded,
      );

      final json = log.toJson();
      expect(json['amount_ml'], 350);
      expect(json['recorded_at'], '2026-11-30T08:00:00.000Z');
      expect(json.containsKey('id'), isFalse);
      expect(json.containsKey('user_id'), isFalse);
    });
  });

  group('WaterDailySummary model', () {
    test('computes progress, percentOfGoal, liters, and clamps progress to 1.0',
        () {
      const mid = WaterDailySummary(totalMl: 1200, goalMl: 2000, logsCount: 4);
      expect(mid.progress, closeTo(0.6, 0.0001));
      expect(mid.percentOfGoal, closeTo(60.0, 0.0001));
      expect(mid.totalLiters, closeTo(1.2, 0.0001));
      expect(mid.goalLiters, closeTo(2.0, 0.0001));

      const over = WaterDailySummary(totalMl: 2500, goalMl: 2000, logsCount: 8);
      expect(over.progress, 1.0);
      expect(over.percentOfGoal, closeTo(125.0, 0.0001));

      const zeroGoal = WaterDailySummary(totalMl: 500, goalMl: 0, logsCount: 2);
      expect(zeroGoal.progress, 0.0);
      expect(zeroGoal.percentOfGoal, 0.0);
    });

    test('empty constructor and fromJson/toJson round-trip work as expected',
        () {
      const empty = WaterDailySummary.empty();
      expect(empty.totalMl, 0);
      expect(empty.goalMl, 2000);
      expect(empty.logsCount, 0);
      expect(empty.progress, 0.0);

      const summary =
          WaterDailySummary(totalMl: 1500, goalMl: 2000, logsCount: 5);
      final parsed = WaterDailySummary.fromJson(summary.toJson());
      expect(parsed.totalMl, 1500);
      expect(parsed.goalMl, 2000);
      expect(parsed.logsCount, 5);
    });
  });

  group('MockWaterService', () {
    test(
        'returns dummy today logs newest-first and computes 1200/2000 mL (60%, 4 logs)',
        () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 14, 0),
      );

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(dummyWaterJson.length));
      expect(logs.map((l) => l.amountMl).toList(), [250, 500, 250, 200]);

      for (var i = 0; i < logs.length - 1; i++) {
        expect(logs[i].recordedAt.isBefore(logs[i + 1].recordedAt), isFalse);
      }

      final summary = await service.getDailySummary();
      expect(summary.totalMl, 1200);
      expect(summary.goalMl, 2000);
      expect(summary.logsCount, 4);
      expect(summary.progress, closeTo(0.6, 0.0001));
      expect(summary.percentOfGoal, closeTo(60.0, 0.0001));
      expect(summary.totalLiters, closeTo(1.2, 0.0001));
      expect(summary.goalLiters, closeTo(2.0, 0.0001));
    });

    test(
      'seeded today water logs always occur at or before now (never future) preserving 1200 mL total',
      () async {
        for (final now in [
          DateTime(2026, 12, 2, 8, 30),
          DateTime(2026, 12, 2, 0, 20),
          DateTime(2026, 12, 2, 14, 0),
        ]) {
          final service = MockWaterService(
            simulatedDelay: Duration.zero,
            clock: () => now,
          );

          final logs = await service.getTodayLogs();
          expect(logs, hasLength(4));
          expect(logs.map((l) => l.amountMl).toList(), [250, 500, 250, 200]);
          for (final log in logs) {
            expect(
              log.recordedAt.isAfter(now),
              isFalse,
              reason: 'Seeded water log ${log.id} should not be after $now',
            );
            expect(log.recordedAt.year, now.year);
            expect(log.recordedAt.month, now.month);
            expect(log.recordedAt.day, now.day);
          }

          final summary = await service.getDailySummary();
          expect(summary.totalMl, 1200);
          expect(summary.percentOfGoal, closeTo(60.0, 0.0001));
        }
      },
    );

    test('scopes getTodayLogs and getDailySummary strictly to today', () async {
      final now = DateTime(2026, 11, 30, 14, 0);
      final yesterday = DateTime(2026, 11, 29, 18, 0);
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => now,
        initialLogs: [
          WaterLog(
            id: 1,
            userId: 'u1',
            amountMl: 500,
            recordedAt: yesterday,
          ),
          WaterLog(
            id: 2,
            userId: 'u1',
            amountMl: 300,
            recordedAt: DateTime(2026, 11, 30, 9, 0),
          ),
        ],
      );

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(1));
      expect(logs.first.id, 2);

      final summary = await service.getDailySummary();
      expect(summary.totalMl, 300);
      expect(summary.logsCount, 1);
    });

    test('addWater defaults recordedAt to now, persists newest-first, and updates summary',
        () async {
      final now = DateTime(2026, 11, 30, 15, 30);
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => now,
      );

      final created = await service.addWater(amountMl: 250);
      expect(created.id, greaterThan(4));
      expect(created.amountMl, 250);
      expect(created.recordedAt, now);

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(5));
      expect(logs.first.id, created.id);

      final summary = await service.getDailySummary();
      expect(summary.totalMl, 1450);
      expect(summary.logsCount, 5);
      expect(summary.percentOfGoal, closeTo(72.5, 0.01));
    });

    test('deleteWater removes log and recomputes daily summary', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        clock: () => DateTime(2026, 11, 30, 14, 0),
      );

      await service.deleteWater(3); // removes 500 mL log

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(3));
      expect(logs.any((l) => l.id == 3), isFalse);

      final summary = await service.getDailySummary();
      expect(summary.totalMl, 700);
      expect(summary.logsCount, 3);
      expect(summary.percentOfGoal, closeTo(35.0, 0.01));
    });

    test('empty initialLogs returns empty list and zeroed summary', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        initialLogs: const [],
      );

      expect(await service.getTodayLogs(), isEmpty);

      final summary = await service.getDailySummary();
      expect(summary.totalMl, 0);
      expect(summary.goalMl, 2000);
      expect(summary.logsCount, 0);
      expect(summary.progress, 0.0);
      expect(summary.percentOfGoal, 0.0);
    });

    test('simulateError throws ApiException across all operations', () async {
      final service = MockWaterService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Simulated water service error',
      );

      await expectLater(
        service.getTodayLogs(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Simulated water service error',
          ),
        ),
      );
      await expectLater(
        service.getDailySummary(),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.addWater(amountMl: 250),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        service.deleteWater(1),
        throwsA(isA<ApiException>()),
      );
    });
  });

  group('AppValidators.waterRecordedAt', () {
    final now = DateTime.utc(2026, 11, 30, 14, 0, 0);

    test('accepts now and timestamps within the last 24 hours', () {
      expect(AppValidators.waterRecordedAt(now, now: now), isNull);
      expect(
        AppValidators.waterRecordedAt(
          now.subtract(const Duration(hours: 2)),
          now: now,
        ),
        isNull,
      );
      expect(
        AppValidators.waterRecordedAt(
          now.subtract(const Duration(hours: 24)),
          now: now,
        ),
        isNull,
      );
    });

    test('rejects future timestamps', () {
      expect(
        AppValidators.waterRecordedAt(
          now.add(const Duration(minutes: 1)),
          now: now,
        ),
        AppValidators.waterFutureTimeError,
      );
      expect(
        AppValidators.waterRecordedAt(
          now.add(const Duration(hours: 2)),
          now: now,
        ),
        AppValidators.waterFutureTimeError,
      );
    });

    test('rejects timestamps older than 24 hours', () {
      expect(
        AppValidators.waterRecordedAt(
          now.subtract(const Duration(hours: 24, minutes: 1)),
          now: now,
        ),
        AppValidators.waterTooOldTimeError,
      );
      expect(
        AppValidators.waterRecordedAt(
          now.subtract(const Duration(hours: 25)),
          now: now,
        ),
        AppValidators.waterTooOldTimeError,
      );
    });
  });
}
