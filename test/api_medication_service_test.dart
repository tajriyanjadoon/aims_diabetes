import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/config/app_config.dart';
import 'package:aims_diabetes/core/config/service_registry.dart';
import 'package:aims_diabetes/core/network/api_client.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/network/token_storage.dart';
import 'package:aims_diabetes/main.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/medication_provider.dart';
import 'package:aims_diabetes/services/api_medication_service.dart';
import 'package:aims_diabetes/services/mock_medication_service.dart';
import 'package:aims_diabetes/services/profile_cache.dart';

/// In-memory fake secure storage for verifying TokenStorage isolation.
class FakeSecureStorage extends FlutterSecureStorage {
  FakeSecureStorage() : super();

  final Map<String, String> _data = {};

  @override
  Future<String?> read({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async =>
      _data[key];

  @override
  Future<void> write({
    required String key,
    required String? value,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    if (value != null) {
      _data[key] = value;
    } else {
      _data.remove(key);
    }
  }

  @override
  Future<void> delete({
    required String key,
    IOSOptions? iOptions,
    AndroidOptions? aOptions,
    LinuxOptions? lOptions,
    WebOptions? webOptions,
    MacOsOptions? mOptions,
    WindowsOptions? wOptions,
  }) async {
    _data.remove(key);
  }
}

/// Minimal fake [HttpClientAdapter] exercising [ApiMedicationService] through
/// the real [ApiClient] + [Dio] request/auth/error pipeline without network.
class _StubHttpClientAdapter implements HttpClientAdapter {
  _StubHttpClientAdapter(this._handler);

  final ResponseBody Function(RequestOptions options) _handler;
  final List<RequestOptions> requests = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<Uint8List>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    requests.add(options);
    return _handler(options);
  }

  @override
  void close({bool force = false}) {}
}

ResponseBody _jsonBody(Object body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

ResponseBody _emptyBody(int statusCode) {
  return ResponseBody.fromString('', statusCode);
}

void main() {
  group('ApiMedicationService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiMedicationService service;
    final fixedClock = DateTime(2026, 11, 30, 14, 15);

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () {
        sessionExpiredCalls++;
      });
      service = ApiMedicationService(apiClient, clock: () => fixedClock);
    });

    test(
      'getMedications calls GET /medications?active_only= with tz_offset and maps optional fields safely',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 10,
              'name': 'Metformin',
              'dosage': '500 mg',
              'form': 'Tablet',
              'frequency': 'twice_daily',
              'times': ['08:00', '20:00'],
              'instructions': 'Take with meals',
              'start_date': '2026-11-01T00:00:00Z',
              'end_date': null,
              'active': true,
              'created_at': '2026-11-01T08:00:00Z',
            },
            {
              'id': 11,
              'name': 'Vitamin D',
              'dosage': null,
              'form': null,
              'frequency': null,
              'times': null,
              'instructions': null,
              'active': false,
              'created_at': '2026-11-10T08:00:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final meds = await service.getMedications();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/medications');
        expect(req.queryParameters['active_only'], isTrue);
        expect(req.queryParameters['tz_offset'], isA<int>());
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        expect(meds, hasLength(2));
        expect(meds[0].id, 10);
        expect(meds[0].name, 'Metformin');
        expect(meds[0].dosage, '500 mg');
        expect(meds[0].form, 'Tablet');
        expect(meds[0].frequency, 'Twice daily');
        expect(meds[0].times, ['08:00', '20:00']);
        expect(meds[0].notes, 'Take with meals');
        expect(meds[0].remindersEnabled, isTrue);

        // Null optional fields fall back safely
        expect(meds[1].id, 11);
        expect(meds[1].name, 'Vitamin D');
        expect(meds[1].dosage, '');
        expect(meds[1].form, 'Tablet');
        expect(meds[1].frequency, 'Once daily');
        expect(meds[1].times, isEmpty);
        expect(meds[1].notes, isNull);
        expect(meds[1].remindersEnabled, isFalse);

        // Explicit activeOnly: false
        await service.getMedications(activeOnly: false);
        expect(adapter.requests.last.queryParameters['active_only'], isFalse);
      },
    );

    test(
      'getMedication, addMedication, updateMedication, and deleteMedication send expected paths and payloads',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          if (options.method == 'POST' && options.path == '/medications') {
            return _jsonBody({
              'id': 42,
              'name': 'Atorvastatin',
              'dosage': '20 mg',
              'form': 'Tablet',
              'frequency': 'twice_daily',
              'times': ['08:00', '20:30'],
              'instructions': 'Before bed',
              'active': true,
              'created_at': '2026-11-30T10:00:00Z',
            }, 201);
          }
          if (options.method == 'GET' && options.path == '/medications/42') {
            return _jsonBody({
              'id': 42,
              'name': 'Atorvastatin',
              'dosage': '20 mg',
              'form': 'Tablet',
              'frequency': 'twice_daily',
              'times': ['08:00', '20:30'],
              'instructions': 'Before bed',
              'active': true,
              'created_at': '2026-11-30T10:00:00Z',
            }, 200);
          }
          if (options.method == 'PUT' && options.path == '/medications/42') {
            return _jsonBody({
              'id': 42,
              'name': 'Atorvastatin',
              'dosage': '40 mg',
              'form': 'Tablet',
              'frequency': 'once_daily',
              'times': ['21:00'],
              'instructions': 'With water',
              'active': true,
              'created_at': '2026-11-30T10:00:00Z',
            }, 200);
          }
          if (options.method == 'DELETE' && options.path == '/medications/42') {
            return _emptyBody(204);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final startDate = DateTime.utc(2026, 12, 1, 0, 0);
        final created = await service.addMedication(
          name: 'Atorvastatin',
          dosage: '20 mg',
          form: 'Tablet',
          frequency: 'Twice daily',
          times: const ['8:00 AM', '8:30 PM'],
          notes: 'Before bed',
          startDate: startDate,
        );

        final postReq = adapter.requests[0];
        expect(postReq.method, 'POST');
        expect(postReq.path, '/medications');
        final postBody = postReq.data as Map<String, dynamic>;
        expect(postBody['name'], 'Atorvastatin');
        expect(postBody['dosage'], '20 mg');
        expect(postBody['form'], 'Tablet');
        expect(postBody['frequency'], 'twice_daily');
        expect(postBody['times'], ['08:00', '20:30']);
        expect(postBody['instructions'], 'Before bed');
        expect(postBody['start_date'], startDate.toIso8601String());
        expect(postBody['active'], isTrue);
        expect(created.id, 42);
        expect(created.times, ['08:00', '20:30']);

        final fetched = await service.getMedication(42);
        expect(adapter.requests[1].method, 'GET');
        expect(adapter.requests[1].path, '/medications/42');
        expect(fetched.name, 'Atorvastatin');

        final updated = await service.updateMedication(
          42,
          dosage: '40 mg',
          frequency: 'Once daily',
          times: const ['9:00 PM'],
          instructions: 'With water',
        );
        final putReq = adapter.requests[2];
        expect(putReq.method, 'PUT');
        expect(putReq.path, '/medications/42');
        final putBody = putReq.data as Map<String, dynamic>;
        expect(putBody, {
          'dosage': '40 mg',
          'frequency': 'once_daily',
          'times': ['21:00'],
          'instructions': 'With water',
        });
        expect(updated.dosage, '40 mg');
        expect(updated.frequency, 'Once daily');
        expect(updated.times, ['21:00']);

        await service.deleteMedication(42);
        expect(adapter.requests[3].method, 'DELETE');
        expect(adapter.requests[3].path, '/medications/42');
      },
    );

    test(
      'getTodaySchedule / getTodayDoses maps taken, skipped, and pending items with nullable dose_id and taken_at',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'scheduled': 3,
            'taken': 1,
            'items': [
              {
                'medication_id': 1,
                'name': 'Metformin',
                'dosage': '500 mg',
                'time': '20:00',
                'status': 'pending',
                'dose_id': null,
                'taken_at': null,
              },
              {
                'medication_id': 1,
                'name': 'Metformin',
                'dosage': '500 mg',
                'time': '08:00',
                'status': 'taken',
                'dose_id': 501,
                'taken_at': '2026-11-30T08:05:00Z',
              },
              {
                'medication_id': 2,
                'name': 'Vitamin D',
                'dosage': '1000 IU',
                'time': '09:00',
                'status': 'skipped',
                'dose_id': 502,
                'taken_at': '2026-11-30T09:10:00Z',
              },
            ],
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final schedule = await service.getTodaySchedule();

        expect(adapter.requests.single.method, 'GET');
        expect(adapter.requests.single.path, '/medications/today');
        expect(
          adapter.requests.single.queryParameters['date'],
          '2026-11-30',
        );
        expect(adapter.requests.single.queryParameters['tz_offset'], isA<int>());

        expect(schedule.date, '2026-11-30');
        expect(schedule.scheduled, 3);
        expect(schedule.taken, 1);
        expect(schedule.items, hasLength(3));

        // Sorted chronologically: 08:00, 09:00, 20:00
        final morning = schedule.items[0];
        expect(morning.id, 501);
        expect(morning.medicationId, 1);
        expect(morning.medicationName, 'Metformin');
        expect(morning.dosage, '500 mg');
        expect(morning.scheduledAt, DateTime(2026, 11, 30, 8, 0));
        expect(morning.isTaken, isTrue);
        expect(
          morning.takenAt,
          DateTime.utc(2026, 11, 30, 8, 5).toLocal(),
        );

        final skipped = schedule.items[1];
        expect(skipped.id, 502);
        expect(skipped.isTaken, isFalse);
        expect(skipped.takenAt, isNull);

        final pending = schedule.items[2];
        expect(pending.id, isNegative); // Synthetic non-colliding slot ID
        expect(pending.medicationId, 1);
        expect(pending.scheduledAt, DateTime(2026, 11, 30, 20, 0));
        expect(pending.isTaken, isFalse);
        expect(pending.takenAt, isNull);
      },
    );

    test(
      'recordDose sends lowercase status + tz_offset, and toggleDoseTaken deletes real dose_id on untake (no skipped POST)',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          if (options.method == 'GET' && options.path == '/medications/today') {
            return _jsonBody({
              'date': '2026-11-30',
              'scheduled': 2,
              'taken': 1,
              'items': [
                {
                  'medication_id': 1,
                  'name': 'Metformin',
                  'dosage': '500 mg',
                  'time': '08:00',
                  'status': 'taken',
                  'dose_id': 501,
                  'taken_at': '2026-11-30T08:05:00Z',
                },
                {
                  'medication_id': 1,
                  'name': 'Metformin',
                  'dosage': '500 mg',
                  'time': '20:00',
                  'status': 'pending',
                  'dose_id': null,
                  'taken_at': null,
                },
              ],
            }, 200);
          }
          if (options.method == 'POST' && options.path == '/medications/1/doses') {
            final body = options.data as Map<String, dynamic>;
            return _jsonBody({
              'id': 777,
              'medication_id': 1,
              'scheduled_time': body['scheduled_time'],
              'status': body['status'],
              'taken_at': '2026-11-30T14:15:00Z',
            }, 201);
          }
          if (options.method == 'DELETE' &&
              options.path == '/medications/1/doses/501') {
            return _emptyBody(204);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        // Direct recordDose normalizes uppercase status to lowercase and sends tz_offset
        final direct = await service.recordDose(
          1,
          scheduledTime: '8:00 AM',
          status: 'TAKEN',
          takenAt: DateTime.utc(2026, 11, 30, 8, 10),
        );
        expect(adapter.requests[0].method, 'POST');
        expect(adapter.requests[0].path, '/medications/1/doses');
        expect(adapter.requests[0].queryParameters['tz_offset'], isA<int>());
        expect(adapter.requests[0].data, {
          'scheduled_time': '08:00',
          'status': 'taken',
          'taken_at': '2026-11-30T08:10:00.000Z',
        });
        expect(direct.id, 777);
        expect(direct.isTaken, isTrue);

        // Load today's schedule so toggleDoseTaken has slot metadata
        final today = await service.getTodayDoses();
        final takenSlot = today[0];
        final pendingSlot = today[1];
        expect(takenSlot.id, 501);
        expect(pendingSlot.id, isNegative);

        // Pending (synthetic negative id) -> toggle POSTs status "taken"
        final markedTaken = await service.toggleDoseTaken(pendingSlot.id);
        final markTakenBody = adapter.requests[2].data as Map<String, dynamic>;
        expect(adapter.requests[2].method, 'POST');
        expect(adapter.requests[2].path, '/medications/1/doses');
        expect(adapter.requests[2].queryParameters['tz_offset'], isA<int>());
        expect(markTakenBody['scheduled_time'], '20:00');
        expect(markTakenBody['status'], 'taken');
        expect(markedTaken.id, 777);
        expect(markedTaken.isTaken, isTrue);
        expect(markedTaken.medicationName, 'Metformin');

        // Taken (real positive dose_id 501) -> toggle sends DELETE /medications/1/doses/501 (NO POST skipped!)
        final untaken = await service.toggleDoseTaken(takenSlot.id);
        expect(adapter.requests[3].method, 'DELETE');
        expect(adapter.requests[3].path, '/medications/1/doses/501');
        expect(untaken.isTaken, isFalse);
        expect(untaken.takenAt, isNull);
        expect(untaken.id, isNegative);
      },
    );

    test(
      'deleteDose sends DELETE /medications/{medId}/doses/{doseId} and untimed slots map without synthetic 08:00',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          if (options.method == 'GET' && options.path == '/medications/today') {
            return _jsonBody({
              'date': '2026-11-30',
              'scheduled': 1,
              'taken': 0,
              'items': [
                {
                  'medication_id': 9,
                  'name': 'PRN Insulin',
                  'dosage': '4 units',
                  'time': null,
                  'status': 'pending',
                  'dose_id': null,
                  'taken_at': null,
                },
              ],
            }, 200);
          }
          if (options.method == 'POST' && options.path == '/medications/9/doses') {
            return _jsonBody({
              'id': 910,
              'medication_id': 9,
              'scheduled_time': null,
              'status': 'taken',
              'taken_at': '2026-11-30T14:15:00Z',
            }, 201);
          }
          if (options.method == 'DELETE' &&
              options.path == '/medications/9/doses/910') {
            return _emptyBody(204);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final doses = await service.getTodayDoses();
        expect(doses, hasLength(1));
        expect(doses.single.scheduledAt, DateTime(2026, 11, 30, 0, 0));

        // Toggling untimed pending slot sends POST without scheduled_time
        final taken = await service.toggleDoseTaken(doses.single.id);
        final postBody = adapter.requests[1].data as Map<String, dynamic>;
        expect(postBody.containsKey('scheduled_time'), isFalse);
        expect(postBody['status'], 'taken');
        expect(taken.id, 910);

        await service.deleteDose(9, 910);
        expect(adapter.requests[2].method, 'DELETE');
        expect(adapter.requests[2].path, '/medications/9/doses/910');
      },
    );

    test(
      'getWeeklyAdherence and getSummary map adherence counts and percent fallback accurately',
      () async {
        // Case 1: Backend provides taken + scheduled counts alongside adherence_percent
        final withCountsAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/medications/today') {
            return _jsonBody({
              'date': '2026-11-30',
              'scheduled': 3,
              'taken': 2,
              'items': const [],
            }, 200);
          }
          if (options.path == '/medications/adherence') {
            return _jsonBody({
              'week_start': '2026-11-30',
              'week_end': '2026-12-06',
              'taken': 11,
              'scheduled': 12,
              'adherence_percent': 91.7,
            }, 200);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = withCountsAdapter;

        final summary = await service.getSummary();
        expect(summary.todayTaken, 2);
        expect(summary.todayTotal, 3);
        expect(summary.weeklyTaken, 11);
        expect(summary.weeklyTotal, 12);
        expect(summary.weeklyAdherencePercent, 92);

        final adherenceReq = withCountsAdapter.requests
            .firstWhere((r) => r.path == '/medications/adherence');
        expect(adherenceReq.queryParameters['week'], '2026-11-30');
        expect(adherenceReq.queryParameters['tz_offset'], isA<int>());

        // Case 2: Backend only provides week_start, week_end, adherence_percent
        final percentOnlyAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/medications/today') {
            return _jsonBody({
              'date': '2026-11-30',
              'scheduled': 2,
              'taken': 1,
              'items': const [],
            }, 200);
          }
          return _jsonBody({
            'week_start': '2026-11-30',
            'week_end': '2026-12-06',
            'adherence_percent': 84.6,
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = percentOnlyAdapter;

        final pctSummary = await service.getSummary();
        expect(pctSummary.todayTaken, 1);
        expect(pctSummary.todayTotal, 2);
        expect(pctSummary.weeklyAdherencePercent, 85);
      },
    );

    test(
      'getDosesForMedication and getRecentDoses fetch per-medication doses, deduplicate with today, and sort newest-first',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/medications') {
            return _jsonBody([
              {
                'id': 1,
                'name': 'Metformin',
                'dosage': '500 mg',
                'form': 'Tablet',
                'frequency': 'once_daily',
                'times': ['08:00'],
                'active': true,
              },
            ], 200);
          }
          if (options.path == '/medications/today') {
            return _jsonBody({
              'date': '2026-11-30',
              'scheduled': 1,
              'taken': 1,
              'items': [
                {
                  'medication_id': 1,
                  'name': 'Metformin',
                  'dosage': '500 mg',
                  'time': '08:00',
                  'status': 'taken',
                  'dose_id': 901,
                  'taken_at': '2026-11-30T08:05:00Z',
                },
              ],
            }, 200);
          }
          if (options.path == '/medications/1/doses') {
            return _jsonBody([
              {
                'id': 901,
                'medication_id': 1,
                'scheduled_time': '08:00',
                'status': 'taken',
                'taken_at': '2026-11-30T08:05:00Z',
              },
              {
                'id': 899,
                'medication_id': 1,
                'scheduled_time': '08:00',
                'status': 'taken',
                'taken_at': '2026-11-29T08:02:00Z',
              },
            ], 200);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final recent = await service.getRecentDoses();
        expect(recent, hasLength(2));
        expect(recent[0].id, 901);
        expect(recent[1].id, 899);
        expect(recent[1].medicationName, 'Metformin');
        expect(recent[1].dosage, '500 mg');
        expect(recent[0].scheduledAt.isAfter(recent[1].scheduledAt), isTrue);

        final dosesReq = adapter.requests
            .firstWhere((r) => r.path == '/medications/1/doses');
        expect(dosesReq.queryParameters['days'], 7);
      },
    );

    test(
      '429 Too Many Requests throws rate-limited ApiException without clearing tokens or logging out',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Rate limit exceeded'}, 429);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          service.getMedications(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 429)
                .having((e) => e.isRateLimited, 'isRateLimited', isTrue)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse)
                .having(
                  (e) => e.message,
                  'message',
                  'Too many attempts. Please wait a moment and try again.',
                ),
          ),
        );
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'valid_jwt_access');
        expect(await tokenStorage.readRefresh(), 'valid_jwt_refresh');
      },
    );

    test(
      '401 Unauthorized refreshes once via ApiClient, and expires session when refresh fails with 401',
      () async {
        // 1. 401 -> refresh 200 -> retry succeeds
        final refreshSuccessAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({
              'access_token': 'renewed_jwt_access',
              'refresh_token': 'renewed_jwt_refresh',
            }, 200);
          }
          if (options.headers['Authorization'] == 'Bearer renewed_jwt_access') {
            return _jsonBody([
              {
                'id': 1,
                'name': 'Metformin',
                'dosage': '500 mg',
                'form': 'Tablet',
                'frequency': 'once_daily',
                'times': ['08:00'],
                'active': true,
              },
            ], 200);
          }
          return _jsonBody({'detail': 'Token expired'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

        final meds = await service.getMedications();
        expect(meds, hasLength(1));
        expect(meds.single.name, 'Metformin');
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> clears tokens and triggers session expiry
        final refreshFailedAdapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Session revoked'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = refreshFailedAdapter;

        await expectLater(
          () => service.getTodayDoses(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue),
          ),
        );
        expect(sessionExpiredCalls, 1);
        expect(await tokenStorage.readAccess(), isNull);
        expect(await tokenStorage.readRefresh(), isNull);
      },
    );

    test('Integrates cleanly with unchanged MedicationProvider lifecycle', () async {
      final storedMeds = <Map<String, dynamic>>[];
      var doseTaken = false;

      final adapter = _StubHttpClientAdapter((options) {
        if (options.method == 'POST' && options.path == '/medications') {
          final body = options.data as Map<String, dynamic>;
          final created = <String, dynamic>{
            'id': 1,
            'name': body['name'],
            'dosage': body['dosage'],
            'form': body['form'],
            'frequency': body['frequency'],
            'times': body['times'],
            'instructions': body['instructions'],
            'active': true,
            'created_at': '2026-11-30T08:00:00Z',
          };
          storedMeds.add(created);
          return _jsonBody(created, 201);
        }
        if (options.method == 'GET' && options.path == '/medications') {
          return _jsonBody(storedMeds, 200);
        }
        if (options.method == 'PUT' && options.path == '/medications/1') {
          final body = options.data as Map<String, dynamic>;
          storedMeds[0] = <String, dynamic>{
            ...storedMeds[0],
            ...body,
          };
          return _jsonBody(storedMeds[0], 200);
        }
        if (options.method == 'POST' && options.path == '/medications/1/doses') {
          final body = options.data as Map<String, dynamic>;
          doseTaken = body['status'] == 'taken';
          return _jsonBody({
            'id': 101,
            'medication_id': 1,
            'scheduled_time': body['scheduled_time'],
            'status': body['status'],
            'taken_at': '2026-11-30T08:05:00Z',
          }, 201);
        }
        if (options.method == 'DELETE' &&
            options.path == '/medications/1/doses/101') {
          doseTaken = false;
          return _emptyBody(204);
        }
        if (options.method == 'GET' && options.path == '/medications/today') {
          final items = storedMeds.isEmpty
              ? const <Map<String, dynamic>>[]
              : [
                  {
                    'medication_id': 1,
                    'name': storedMeds.first['name'],
                    'dosage': storedMeds.first['dosage'],
                    'time': '08:00',
                    'status': doseTaken ? 'taken' : 'pending',
                    'dose_id': doseTaken ? 101 : null,
                    'taken_at': doseTaken ? '2026-11-30T08:05:00Z' : null,
                  },
                ];
          return _jsonBody({
            'date': '2026-11-30',
            'scheduled': items.length,
            'taken': doseTaken && items.isNotEmpty ? 1 : 0,
            'items': items,
          }, 200);
        }
        if (options.method == 'GET' &&
            options.path == '/medications/adherence') {
          return _jsonBody({
            'week_start': '2026-11-30',
            'week_end': '2026-12-06',
            'taken': doseTaken && storedMeds.isNotEmpty ? 1 : 0,
            'scheduled': storedMeds.length,
            'adherence_percent':
                doseTaken && storedMeds.isNotEmpty ? 100.0 : 0.0,
          }, 200);
        }
        if (options.method == 'GET' && options.path == '/medications/1/doses') {
          return _jsonBody(const [], 200);
        }
        if (options.method == 'DELETE' && options.path == '/medications/1') {
          storedMeds.clear();
          doseTaken = false;
          return _emptyBody(204);
        }
        return _jsonBody({'detail': 'Not found'}, 404);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = MedicationProvider(service);
      await provider.loadToday();
      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);

      final added = await provider.addMedication(
        name: 'Metformin',
        dosage: '500 mg',
        form: 'Tablet',
        frequency: 'Once daily',
        times: const ['08:00'],
      );
      expect(added, isTrue);
      expect(provider.medications, hasLength(1));
      expect(provider.todayDoses, hasLength(1));
      expect(provider.todayTaken, 0);

      final toggled = await provider.toggleDoseTaken(provider.todayDoses.single.id);
      expect(toggled, isTrue);
      expect(provider.todayTaken, 1);
      expect(provider.weeklyAdherencePercent, 100);

      // Untake via DELETE /medications/1/doses/101 returns slot to pending
      final untoggled =
          await provider.toggleDoseTaken(provider.todayDoses.single.id);
      expect(untoggled, isTrue);
      expect(provider.todayTaken, 0);
      expect(provider.todayDoses.single.isTaken, isFalse);

      // Edit via PUT /medications/1 updates without creating a duplicate
      final updated = await provider.updateMedication(1, dosage: '850 mg');
      expect(updated, isTrue);
      expect(provider.medications, hasLength(1));
      expect(provider.medications.single.dosage, '850 mg');

      final deleted = await provider.deleteMedication(1);
      expect(deleted, isTrue);
      expect(provider.medications, isEmpty);
      expect(provider.todayDoses, isEmpty);
    });
  });

  group('ServiceRegistry and MyApp medication wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.medication as integrated alongside all other live modules',
      () {
        final registry = ServiceRegistry.forTesting(
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(
          registry.integratedModules,
          containsAll(<AppModule>[
            AppModule.auth,
            AppModule.passwordReset,
            AppModule.dashboard,
            AppModule.glucose,
            AppModule.water,
            AppModule.exercise,
            AppModule.medication,
            AppModule.meal,
            AppModule.notification,
            AppModule.risk,
            AppModule.analytics,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiMedicationService while USE_MOCKS and USE_MOCK_MEDICATION fall back to MockMedicationService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.medication), isTrue);
        expect(liveRegistry.medicationService(), isA<ApiMedicationService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.medication), isFalse);
        expect(
          globalMockRegistry.medicationService(),
          isA<MockMedicationService>(),
        );

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.medication,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.medication), isFalse);
        expect(
          moduleMockRegistry.medicationService(),
          isA<MockMedicationService>(),
        );
      },
    );

    testWidgets(
      'MyApp exposes MedicationProvider constructed from registry.medicationService()',
      (tester) async {
        final registry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        final authProvider = AuthProvider(registry.authService());
        final medicationProvider =
            MedicationProvider(registry.medicationService());

        await tester.pumpWidget(
          MyApp(
            authProvider: authProvider,
            medicationProvider: medicationProvider,
          ),
        );

        final context = tester.element(find.byType(Navigator).first);
        expect(
          Provider.of<MedicationProvider>(context, listen: false),
          same(medicationProvider),
        );
      },
    );
  });
}
