import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_dashboard.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/models/dashboard_model.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/services/dashboard_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';

/// Controllable fake service for deterministic provider state tests.
class _ControllableDashboardService implements DashboardService {
  int callCount = 0;
  Completer<DashboardData>? nextCompleter;
  bool shouldThrow = false;
  ApiException errorToThrow = ApiException('Simulated failure', statusCode: 503);

  @override
  Future<DashboardData> getDashboard() async {
    callCount++;
    if (nextCompleter != null) {
      return nextCompleter!.future;
    }
    if (shouldThrow) {
      throw errorToThrow;
    }
    return DashboardData.fromJson(dummyDashboardJson());
  }
}

void main() {
  group('DashboardData & Nested Models', () {
    test('1. Deserializes dummyDashboardJson completely and round-trips via toJson', () {
      final data = DashboardData.fromJson(dummyDashboardJson());

      expect(data.unreadNotifications, 1);
      expect(data.syncedAt, isNotNull);

      final roundTrip = DashboardData.fromJson(data.toJson());
      expect(roundTrip.glucose?.glucoseValue, 112.0);
      expect(roundTrip.water.consumedLiters, 1.2);
      expect(roundTrip.exercise.activeMinutes, 42);
      expect(roundTrip.medication.takenDoses, 1);
      expect(roundTrip.reminders.length, 3);
      expect(roundTrip.risk?.riskLevel, 'Low Risk');
    });

    test('2. Parses all nested Figma reference models accurately', () {
      final data = DashboardData.fromJson(dummyDashboardJson());

      // Glucose
      final glucose = data.glucose!;
      expect(glucose.glucoseValue, 112.0);
      expect(glucose.unit, 'mg/dL');
      expect(glucose.measurementType, 'Fasting');
      expect(glucose.status, 'In range');
      expect(glucose.trendLabel, 'Stable vs. yesterday');
      expect(glucose.sparklinePoints.length, 7);
      expect(glucose.sparklinePoints.last, 112.0);
      expect(glucose.recordedAt, isNotNull);

      // Water
      expect(data.water.consumedLiters, 1.2);
      expect(data.water.goalLiters, 2.0);
      expect(data.water.progress, closeTo(0.6, 0.001));

      // Exercise
      expect(data.exercise.activeMinutes, 42);
      expect(data.exercise.goalMinutes, 60);
      expect(data.exercise.progress, closeTo(0.7, 0.001));

      // Medication
      expect(data.medication.takenDoses, 1);
      expect(data.medication.totalDoses, 2);
      expect(data.medication.progress, closeTo(0.5, 0.001));

      // Reminders
      expect(data.reminders.length, 3);
      expect(data.reminders[0].title, 'Metformin 500 mg');
      expect(data.reminders[0].subtitle, 'After breakfast');
      expect(data.reminders[0].timeLabel, '1:00 PM');
      expect(data.reminders[0].category, 'medication');
      expect(data.reminders[1].title, 'Drink a glass of water');
      expect(data.reminders[1].timeLabel, 'Now');
      expect(data.reminders[2].title, 'Log your lunch');
      expect(data.reminders[2].timeLabel, '2:00 PM');

      // Prediabetes Risk
      final risk = data.risk!;
      expect(risk.riskLevel, 'Low Risk');
      expect(risk.assessmentName, 'CDC Risk Test');
      expect(risk.updatedLabel, 'updated 2 weeks ago');
      expect(risk.score, 3);
      expect(risk.maxScore, 11);
      expect(risk.assessedAt, isNotNull);
    });

    test('3. Handles numeric conversions safely across int, double, and string inputs', () {
      final data = DashboardData.fromJson({
        'glucose': {
          'glucose_value': 112, // int instead of double
          'measurement_type': 'Fasting',
          'status': 'In range',
          'sparkline_points': [100, 105.5, '110', 112],
          'recorded_at': '2026-11-27T08:30:00', // UTC without Z
        },
        'water': {
          'consumed_liters': 1, // int
          'goal_liters': 2, // int
        },
        'exercise': {
          'active_minutes': 45.0, // double
          'goal_minutes': 60.0, // double
        },
        'medication': {
          'taken_doses': '2',
          'total_doses': 2.0,
        },
        'reminders': const [],
        'risk': {
          'risk_level': 'Low Risk',
          'score': 3.0,
          'max_score': 11.0,
        },
        'unread_notifications': 2.0,
      });

      expect(data.glucose!.glucoseValue, isA<double>());
      expect(data.glucose!.glucoseValue, 112.0);
      expect(data.glucose!.sparklinePoints, [100.0, 105.5, 110.0, 112.0]);
      expect(data.glucose!.recordedAt, isNotNull);
      expect(data.water.consumedLiters, 1.0);
      expect(data.water.goalLiters, 2.0);
      expect(data.exercise.activeMinutes, 45);
      expect(data.exercise.goalMinutes, 60);
      expect(data.medication.takenDoses, 2);
      expect(data.medication.totalDoses, 2);
      expect(data.risk!.score, 3);
      expect(data.unreadNotifications, 2);
    });

    test('4. Handles nullable and missing fields gracefully without throwing', () {
      final data = DashboardData.fromJson({
        'glucose': null,
        'risk': null,
        'reminders': null,
        'synced_at': 'not-a-valid-date',
      });

      expect(data.glucose, isNull);
      expect(data.risk, isNull);
      expect(data.reminders, isEmpty);
      expect(data.unreadNotifications, 0);
      expect(data.syncedAt, isNull);
      expect(data.water.consumedLiters, 0.0);
      expect(data.water.goalLiters, 2.0);
      expect(data.exercise.activeMinutes, 0);
      expect(data.medication.totalDoses, 0);
      expect(data.medication.progress, 0.0);
    });
  });

  group('MockDashboardService', () {
    test('5. Returns parsed DashboardData successfully on default mock mode', () async {
      final service = MockDashboardService(simulatedDelay: Duration.zero);

      final result = await service.getDashboard();

      expect(result, isA<DashboardData>());
      expect(result.glucose?.glucoseValue, 112.0);
      expect(result.reminders.length, 3);
      expect(result.risk?.riskLevel, 'Low Risk');
    });

    test('6. Throws ApiException when simulateError is true', () async {
      final service = MockDashboardService(
        simulatedDelay: Duration.zero,
        simulateError: true,
        simulatedErrorMessage: 'Simulated dashboard error',
      );

      await expectLater(
        service.getDashboard(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.message, 'message', 'Simulated dashboard error')
              .having((e) => e.statusCode, 'statusCode', 500),
        ),
      );
    });

    test('6b. Stamps all dates relative to injected clock and never in the future', () async {
      final firstClock = DateTime.utc(2027, 5, 10, 14, 30);
      final secondClock = DateTime.utc(2028, 2, 20, 9, 15);

      final firstService = MockDashboardService(
        simulatedDelay: Duration.zero,
        clock: () => firstClock,
      );
      final secondService = MockDashboardService(
        simulatedDelay: Duration.zero,
        clock: () => secondClock,
      );

      final first = await firstService.getDashboard();
      final second = await secondService.getDashboard();

      expect(first.syncedAt!.toUtc(), firstClock);
      expect(first.glucose!.recordedAt!.toUtc(), firstClock.subtract(const Duration(minutes: 5)));
      expect(first.risk!.assessedAt!.toUtc(), firstClock.subtract(const Duration(days: 14)));
      expect(first.glucose!.recordedAt!.isAfter(firstClock), isFalse);
      expect(first.risk!.assessedAt!.isAfter(firstClock), isFalse);
      expect(first.syncedAt!.isAfter(firstClock), isFalse);

      expect(second.syncedAt!.toUtc(), secondClock);
      expect(second.glucose!.recordedAt!.toUtc(), secondClock.subtract(const Duration(minutes: 5)));
      expect(second.risk!.assessedAt!.toUtc(), secondClock.subtract(const Duration(days: 14)));
      expect(second.syncedAt, isNot(first.syncedAt));
    });
  });

  group('DashboardProvider', () {
    test('7. Emits loading state while fetching and prevents duplicate concurrent calls', () async {
      final service = _ControllableDashboardService();
      final completer = Completer<DashboardData>();
      service.nextCompleter = completer;

      final provider = DashboardProvider(service);
      final loadingSnapshots = <bool>[];
      provider.addListener(() => loadingSnapshots.add(provider.isLoading));

      // Trigger two concurrent loads — second must be ignored while in-flight
      final future1 = provider.loadDashboard();
      final future2 = provider.loadDashboard();

      expect(provider.isLoading, isTrue);
      expect(provider.hasLoaded, isFalse);
      expect(service.callCount, 1);

      completer.complete(DashboardData.fromJson(dummyDashboardJson()));
      await Future.wait([future1, future2]);

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isTrue);
      expect(loadingSnapshots, [true, false]);
    });

    test('8. Transitions to success state and skips redundant loads without refresh', () async {
      final service = _ControllableDashboardService();
      final provider = DashboardProvider(service);

      await provider.loadDashboard();

      expect(provider.isLoading, isFalse);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isTrue);
      expect(provider.data, isNotNull);
      expect(provider.data!.glucose?.glucoseValue, 112.0);
      expect(service.callCount, 1);

      // Calling again without refresh should be a no-op
      await provider.loadDashboard();
      expect(service.callCount, 1);
    });

    test('9. Captures ApiException message in errorMessage on failure', () async {
      final service = _ControllableDashboardService()
        ..shouldThrow = true
        ..errorToThrow = ApiException('Service temporarily unavailable', statusCode: 503);
      final provider = DashboardProvider(service);

      await provider.loadDashboard();

      expect(provider.isLoading, isFalse);
      expect(provider.hasLoaded, isFalse);
      expect(provider.data, isNull);
      expect(provider.errorMessage, 'Service temporarily unavailable');
    });

    test('10. Re-fetches data when loadDashboard(refresh: true) is called', () async {
      final service = _ControllableDashboardService();
      final provider = DashboardProvider(service);

      await provider.loadDashboard();
      expect(service.callCount, 1);

      await provider.loadDashboard(refresh: true);
      expect(service.callCount, 2);
      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
    });

    test('11. clear() resets all cached dashboard state and notifies listeners', () async {
      final service = _ControllableDashboardService();
      final provider = DashboardProvider(service);

      await provider.loadDashboard();
      expect(provider.data, isNotNull);
      expect(provider.hasLoaded, isTrue);

      var notified = false;
      provider.addListener(() => notified = true);

      provider.clear();

      expect(provider.data, isNull);
      expect(provider.errorMessage, isNull);
      expect(provider.hasLoaded, isFalse);
      expect(provider.isLoading, isFalse);
      expect(notified, isTrue);
    });
  });
}
