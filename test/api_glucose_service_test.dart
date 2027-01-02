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
import 'package:aims_diabetes/providers/glucose_provider.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_glucose_service.dart';
import 'package:aims_diabetes/services/password_reset_service.dart';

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

/// Minimal fake [HttpClientAdapter] to exercise [ApiGlucoseService] through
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
  group('ApiGlucoseService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiGlucoseService service;

    // Fixed local clock: Monday, 2026-11-30 18:00 local time.
    final fixedNow = DateTime(2026, 11, 30, 18, 0);

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiGlucoseService(
        apiClient,
        clock: () => fixedNow,
      );
    });

    test(
      'getReadings sends GET /health-logs/glucose with Bearer + tz_offset and maps status, when, fallback measurement_type, and UTC timestamps',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 101,
              'user_id': '42',
              'measurement_type': 'Pre-Meal',
              'when': 'before_meal',
              'glucose_value': 108.5,
              'notes': 'Before lunch',
              'status': 'normal',
              'recorded_at': '2026-11-30T12:15:00',
            },
            {
              'id': 100,
              'user_id': '42',
              'measurement_type': 'Post-Meal',
              'when': 'after_meal',
              'glucose_value': 164,
              'notes': null,
              'status': 'high',
              'recorded_at': '2026-11-30T09:00:00Z',
            },
            {
              'id': 99,
              'user_id': '42',
              'measurement_type': 'Fasting',
              'when': 'fasting',
              'glucose_value': 64.0,
              'notes': 'Felt shaky',
              'status': 'low',
              'recorded_at': '2026-11-30T06:30:00Z',
            },
            {
              'id': 98,
              'user_id': '42',
              'measurement_type': 'Bedtime',
              'when': 'bedtime',
              'glucose_value': 115.0,
              'notes': null,
              'status': null,
              'recorded_at': '2026-11-29T22:00:00Z',
            },
            {
              'id': 97,
              'user_id': '42',
              'measurement_type': 'Random',
              'when': 'random',
              'glucose_value': 121.0,
              'notes': null,
              'status': 'normal',
              'recorded_at': '2026-11-29T16:00:00Z',
            },
            {
              'id': 96,
              'user_id': '42',
              'measurement_type': 'Custom Legacy Type',
              'when': null,
              'glucose_value': 110.0,
              'notes': null,
              'status': 'normal',
              'recorded_at': '2026-11-29T08:00:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final readings = await service.getReadings();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/glucose');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('days'), isFalse);
        expect(req.queryParameters.containsKey('date'), isFalse);

        expect(readings, hasLength(6));

        // 1. before_meal -> 'Before meal', normal -> 'In range', naive UTC -> UTC instant preserved, mg/dL unchanged
        expect(readings[0].id, 101);
        expect(readings[0].userId, '42');
        expect(readings[0].measurementType, 'Before meal');
        expect(readings[0].glucoseValue, 108.5);
        expect(readings[0].notes, 'Before lunch');
        expect(readings[0].status, 'In range');
        expect(
          readings[0].recordedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 12, 15, 0),
        );

        // 2. after_meal -> 'After meal', high -> 'High'
        expect(readings[1].measurementType, 'After meal');
        expect(readings[1].glucoseValue, 164.0);
        expect(readings[1].status, 'High');

        // 3. fasting -> 'Fasting', low -> 'Low'
        expect(readings[2].measurementType, 'Fasting');
        expect(readings[2].glucoseValue, 64.0);
        expect(readings[2].status, 'Low');

        // 4. bedtime -> 'Bedtime', null status -> classified by model ('In range')
        expect(readings[3].measurementType, 'Bedtime');
        expect(readings[3].status, 'In range');

        // 5. random -> 'Random'
        expect(readings[4].measurementType, 'Random');
        expect(readings[4].status, 'In range');

        // 6. null when -> falls back to backend measurement_type
        expect(readings[5].measurementType, 'Custom Legacy Type');
        expect(readings[5].status, 'In range');
      },
    );

    test('getReadings forwards optional days and date query parameters', () async {
      final adapter = _StubHttpClientAdapter((options) => _jsonBody([], 200));
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.getReadings(days: 14, date: '2026-11-30');

      final req = adapter.requests.single;
      expect(req.path, '/health-logs/glucose');
      expect(req.queryParameters['days'], 14);
      expect(req.queryParameters['date'], '2026-11-30');
      expect(req.queryParameters.containsKey('tz_offset'), isTrue);
    });

    test(
      'addReading sends POST /health-logs/glucose with mapped when, trimmed optional notes, UTC recorded_at, and parses response',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          final body = options.data as Map<String, dynamic>;
          return _jsonBody({
            'id': 205,
            'user_id': '42',
            'measurement_type': 'Post-Meal',
            'when': body['when'],
            'glucose_value': body['glucose_value'],
            'notes': body['notes'],
            'status': 'high',
            'recorded_at': body['recorded_at'] ?? '2026-11-30T14:30:00Z',
          }, 201);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final recordedLocal = DateTime.utc(2026, 11, 30, 14, 30).toLocal();
        final created = await service.addReading(
          measurementType: 'After meal',
          glucoseValue: 158.0,
          notes: '  After rice lunch  ',
          recordedAt: recordedLocal,
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/health-logs/glucose');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        final sentBody = req.data as Map<String, dynamic>;
        expect(sentBody['glucose_value'], 158.0);
        expect(sentBody['when'], 'after_meal');
        expect(sentBody['notes'], 'After rice lunch');
        expect(sentBody['recorded_at'], '2026-11-30T14:30:00.000Z');
        expect(sentBody.containsKey('measurement_type'), isFalse);

        expect(created.id, 205);
        expect(created.measurementType, 'After meal');
        expect(created.glucoseValue, 158.0);
        expect(created.notes, 'After rice lunch');
        expect(created.status, 'High');
        expect(
          created.recordedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 14, 30),
        );

        // Blank notes & null recordedAt are omitted cleanly; all UI labels map to snake_case when
        final labelExpectations = <String, String>{
          'Fasting': 'fasting',
          'Before meal': 'before_meal',
          'Bedtime': 'bedtime',
          'Random': 'random',
        };
        for (final entry in labelExpectations.entries) {
          adapter.requests.clear();
          await service.addReading(
            measurementType: entry.key,
            glucoseValue: 105.0,
            notes: '   ',
          );
          final body = adapter.requests.single.data as Map<String, dynamic>;
          expect(body['when'], entry.value);
          expect(body.containsKey('notes'), isFalse);
          expect(body.containsKey('recorded_at'), isFalse);
        }
      },
    );

    test('deleteReading sends DELETE /health-logs/glucose/{id} and handles 204 No Content', () async {
      final adapter = _StubHttpClientAdapter((options) => _emptyBody(204));
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.deleteReading(205);

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'DELETE');
      expect(req.path, '/health-logs/glucose/205');
      expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
    });

    test(
      'getSummary combines GET /summary?days=7 and GET /health-logs/glucose?days=7 into counts, readingsPerDay, and 7-day local dailySeries',
      () async {
        // Local dates relative to fixedNow (Mon 2026-11-30):
        // Window is Tue 2026-11-24 .. Mon 2026-11-30 (7 days).
        final day1Morning = DateTime(2026, 11, 24, 8, 0).toUtc().toIso8601String();
        final day7Morning = DateTime(2026, 11, 30, 8, 0).toUtc().toIso8601String();
        final day7Noon = DateTime(2026, 11, 30, 12, 30).toUtc().toIso8601String();
        final day7Evening = DateTime(2026, 11, 30, 17, 0).toUtc().toIso8601String();

        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/health-logs/glucose/summary') {
            return _jsonBody({
              'total_readings': 4,
              'average_glucose': 117.5,
              'time_in_range_percent': 50.0,
              'estimated_hba1c': 5.7,
              'hyperglycemia_readings': 1,
              'hypoglycemia_readings': 1,
              'status': 'moderate',
            }, 200);
          }
          if (options.path == '/health-logs/glucose') {
            return _jsonBody([
              {
                'id': 4,
                'user_id': '42',
                'measurement_type': 'Post-Meal',
                'when': 'after_meal',
                'glucose_value': 180.0,
                'notes': null,
                'status': 'high',
                'recorded_at': day7Evening,
              },
              {
                'id': 3,
                'user_id': '42',
                'measurement_type': 'Pre-Meal',
                'when': 'before_meal',
                'glucose_value': 120.0,
                'notes': null,
                'status': 'normal',
                'recorded_at': day7Noon,
              },
              {
                'id': 2,
                'user_id': '42',
                'measurement_type': 'Fasting',
                'when': 'fasting',
                'glucose_value': 60.0,
                'notes': null,
                'status': 'low',
                'recorded_at': day7Morning,
              },
              {
                'id': 1,
                'user_id': '42',
                'measurement_type': 'Fasting',
                'when': 'fasting',
                'glucose_value': 110.0,
                'notes': null,
                'status': 'normal',
                'recorded_at': day1Morning,
              },
            ], 200);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getSummary(days: 7);

        expect(adapter.requests, hasLength(2));
        expect(adapter.requests[0].path, '/health-logs/glucose/summary');
        expect(adapter.requests[0].queryParameters['days'], 7);
        expect(adapter.requests[0].queryParameters.containsKey('tz_offset'), isTrue);
        expect(adapter.requests[1].path, '/health-logs/glucose');
        expect(adapter.requests[1].queryParameters['days'], 7);
        expect(adapter.requests[1].queryParameters.containsKey('tz_offset'), isTrue);

        expect(summary.totalReadings, 4);
        expect(summary.averageGlucose, 117.5);
        expect(summary.timeInRangePercent, 50.0);
        expect(summary.lowCount, 1);
        expect(summary.highCount, 1);
        expect(summary.inRangeCount, 2); // 4 - 1 - 1
        expect(summary.readingsPerDay, closeTo(4 / 7, 0.0001));
        expect(summary.targetMin, 70.0);
        expect(summary.targetMax, 140.0);

        // 7-day series: Tue Nov 24 -> Mon Nov 30 (oldest -> newest)
        expect(summary.dailySeries, hasLength(7));
        expect(
          summary.dailySeries.map((p) => p.dayLabel).toList(),
          ['Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun', 'Mon'],
        );

        // Day 1 (Tue Nov 24): 1 reading @ 110.0
        expect(summary.dailySeries.first.date, DateTime(2026, 11, 24));
        expect(summary.dailySeries.first.readingCount, 1);
        expect(summary.dailySeries.first.averageGlucose, 110.0);

        // Days 2..6 (Wed..Sun): 0 readings -> null gaps
        for (var i = 1; i <= 5; i++) {
          expect(summary.dailySeries[i].readingCount, 0);
          expect(summary.dailySeries[i].averageGlucose, isNull);
          expect(summary.dailySeries[i].hasReadings, isFalse);
        }

        // Day 7 (Mon Nov 30): 3 readings (60, 120, 180) -> avg 120.0
        expect(summary.dailySeries.last.date, DateTime(2026, 11, 30));
        expect(summary.dailySeries.last.readingCount, 3);
        expect(summary.dailySeries.last.averageGlucose, closeTo(120.0, 0.001));
      },
    );

    test('getSummary returns empty dailySeries and zeroed counts when user has 0 readings', () async {
      final adapter = _StubHttpClientAdapter((options) {
        if (options.path == '/health-logs/glucose/summary') {
          return _jsonBody({
            'total_readings': 0,
            'average_glucose': 0.0,
            'time_in_range_percent': 0.0,
            'estimated_hba1c': 0.0,
            'hyperglycemia_readings': 0,
            'hypoglycemia_readings': 0,
            'status': 'no_data',
          }, 200);
        }
        return _jsonBody([], 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final summary = await service.getSummary(days: 7);
      expect(summary.totalReadings, 0);
      expect(summary.averageGlucose, 0.0);
      expect(summary.readingsPerDay, 0.0);
      expect(summary.lowCount, 0);
      expect(summary.inRangeCount, 0);
      expect(summary.highCount, 0);
      expect(summary.dailySeries, isEmpty);
    });

    test('HTTP 429 maps to friendly rate-limit ApiException without clearing tokens or expiring session', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody(
          {'error': 'Rate limit exceeded: 60 per 1 minute'},
          429,
        );
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => service.getReadings(),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 429)
              .having((e) => e.isRateLimited, 'isRateLimited', isTrue)
              .having(
                (e) => e.message,
                'message',
                ApiException.rateLimitMessage,
              ),
        ),
      );

      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'valid_jwt_access');
      expect(await tokenStorage.readRefresh(), 'valid_jwt_refresh');
    });

    test('HTTP 401 refreshes token once and retries, or expires session when refresh returns 401', () async {
      // 1. 401 -> refresh 200 -> retry succeeds
      final refreshSuccessAdapter = _StubHttpClientAdapter((options) {
        if (options.path == '/auth/refresh') {
          return _jsonBody({
            'access_token': 'renewed_jwt_access',
            'refresh_token': 'renewed_jwt_refresh',
            'token_type': 'bearer',
            'expires_in': 3600,
          }, 200);
        }
        if (options.headers['Authorization'] == 'Bearer renewed_jwt_access') {
          return _jsonBody([
            {
              'id': 1,
              'user_id': '42',
              'measurement_type': 'Fasting',
              'when': 'fasting',
              'glucose_value': 104.0,
              'notes': null,
              'status': 'normal',
              'recorded_at': '2026-11-30T07:00:00Z',
            },
          ], 200);
        }
        return _jsonBody({'detail': 'Token has expired.'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

      final readings = await service.getReadings();
      expect(readings, hasLength(1));
      expect(readings.single.glucoseValue, 104.0);
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

      // 2. 401 -> refresh 401 -> expires session and surfaces 401 ApiException
      final refreshRevokedAdapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Session revoked'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshRevokedAdapter;

      await expectLater(
        () => service.deleteReading(1),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue),
        ),
      );
      expect(sessionExpiredCalls, 1);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('Integrates cleanly with unchanged GlucoseProvider lifecycle', () async {
      final stored = <Map<String, dynamic>>[];
      final adapter = _StubHttpClientAdapter((options) {
        if (options.method == 'POST' &&
            options.path == '/health-logs/glucose') {
          final body = options.data as Map<String, dynamic>;
          final created = <String, dynamic>{
            'id': 1,
            'user_id': '42',
            'measurement_type': 'Fasting',
            'when': body['when'],
            'glucose_value': body['glucose_value'],
            'notes': body['notes'],
            'status': 'normal',
            'recorded_at': '2026-11-30T08:00:00Z',
          };
          stored.insert(0, created);
          return _jsonBody(created, 201);
        }
        if (options.method == 'DELETE' &&
            options.path == '/health-logs/glucose/1') {
          stored.removeWhere((item) => item['id'] == 1);
          return _emptyBody(204);
        }
        if (options.path == '/health-logs/glucose/summary') {
          final total = stored.length;
          return _jsonBody({
            'total_readings': total,
            'average_glucose': total == 0 ? 0.0 : 112.0,
            'time_in_range_percent': total == 0 ? 0.0 : 100.0,
            'estimated_hba1c': 5.5,
            'hyperglycemia_readings': 0,
            'hypoglycemia_readings': 0,
            'status': total == 0 ? 'no_data' : 'good',
          }, 200);
        }
        return _jsonBody(stored, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = GlucoseProvider(service);
      await provider.loadReadings();
      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);

      final added = await provider.addReading(
        measurementType: 'Fasting',
        glucoseValue: 112.0,
      );
      expect(added, isTrue);
      expect(provider.readings, hasLength(1));
      expect(provider.latestReading?.status, 'In range');
      expect(provider.summary.totalReadings, 1);
      expect(provider.summary.inRangeCount, 1);

      final deleted = await provider.deleteReading(1);
      expect(deleted, isTrue);
      expect(provider.isEmpty, isTrue);
    });
  });

  group('ServiceRegistry & MyApp GlucoseProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test('ServiceRegistry marks AppModule.glucose as integrated alongside auth and passwordReset', () {
      final registry = ServiceRegistry.forTesting(
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(
        registry.integratedModules,
        containsAll(<AppModule>[
          AppModule.auth,
          AppModule.passwordReset,
          AppModule.glucose,
        ]),
      );
    });

    test('Live configuration selects ApiGlucoseService while mock flags fall back to MockGlucoseService', () {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(liveRegistry.useReal(AppModule.glucose), isTrue);
      expect(liveRegistry.glucoseService(), isA<ApiGlucoseService>());

      final globalMockRegistry = ServiceRegistry.forTesting(
        useMocks: true,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(globalMockRegistry.useReal(AppModule.glucose), isFalse);
      expect(globalMockRegistry.glucoseService(), isA<MockGlucoseService>());

      final moduleMockRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (module) => module == AppModule.glucose,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(moduleMockRegistry.useReal(AppModule.glucose), isFalse);
      expect(moduleMockRegistry.glucoseService(), isA<MockGlucoseService>());
      expect(moduleMockRegistry.authService(), isA<AuthService>());
      expect(
        moduleMockRegistry.passwordResetService(),
        isA<ApiPasswordResetService>(),
      );
    });

    testWidgets('MyApp exposes injected registry-backed GlucoseProvider', (tester) async {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      final authProvider = AuthProvider(liveRegistry.authService());
      await authProvider.initialize();
      final injectedGlucoseProvider =
          GlucoseProvider(liveRegistry.glucoseService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          glucoseProvider: injectedGlucoseProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<GlucoseProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedGlucoseProvider));
    });
  });
}
