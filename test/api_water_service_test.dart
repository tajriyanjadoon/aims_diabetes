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
import 'package:aims_diabetes/models/water_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/water_provider.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_water_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiWaterService] through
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
  group('ApiWaterService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiWaterService service;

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
      service = ApiWaterService(
        apiClient,
        clock: () => fixedNow,
      );
    });

    test(
      'getTodayLogs sends GET /health-logs/water?date=YYYY-MM-DD with Bearer + tz_offset and maps ml + UTC timestamps',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 202,
              'amount_ml': 500,
              'recorded_at': '2026-11-30T11:30:00Z',
            },
            {
              'id': 201,
              'amount_ml': 250,
              'recorded_at': '2026-11-30T08:15:00',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final logs = await service.getTodayLogs();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/water');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['date'], '2026-11-30');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('days'), isFalse);

        expect(logs, hasLength(2));

        // 1:1 mL mapping + UTC instant preserved (both Z and naive UTC)
        expect(logs[0].id, 202);
        expect(logs[0].userId, '');
        expect(logs[0].amountMl, 500);
        expect(logs[0].recordedAt.isUtc, isFalse);
        expect(
          logs[0].recordedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 11, 30, 0),
        );

        expect(logs[1].id, 201);
        expect(logs[1].amountMl, 250);
        expect(
          logs[1].recordedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 8, 15, 0),
        );
      },
    );

    test(
      'getRecentLogs sends GET /health-logs/water?days=7 with Bearer + tz_offset and maps multi-day entries',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 302,
              'amount_ml': 300,
              'recorded_at': '2026-11-30T09:00:00Z',
            },
            {
              'id': 301,
              'amount_ml': 450,
              'recorded_at': '2026-11-27T14:20:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final logs = await service.getRecentLogs();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/water');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['days'], ApiWaterService.defaultRecentDays);
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('date'), isFalse);

        expect(logs, hasLength(2));
        expect(logs[0].id, 302);
        expect(logs[0].amountMl, 300);
        expect(logs[1].id, 301);
        expect(logs[1].amountMl, 450);
        expect(
          logs[1].recordedAt.toUtc(),
          DateTime.utc(2026, 11, 27, 14, 20, 0),
        );
      },
    );

    test(
      'addWater sends POST /health-logs/water with amount_ml and optional UTC recorded_at, and maps response',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          final body = options.data as Map<String, dynamic>;
          return _jsonBody({
            'id': 405,
            'amount_ml': body['amount_ml'],
            'recorded_at': body['recorded_at'] ?? '2026-11-30T15:00:00Z',
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final recordedLocal = DateTime.utc(2026, 11, 30, 14, 45).toLocal();
        final created = await service.addWater(
          amountMl: 350,
          recordedAt: recordedLocal,
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/health-logs/water');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        final sentBody = req.data as Map<String, dynamic>;
        expect(sentBody['amount_ml'], 350);
        expect(sentBody['recorded_at'], '2026-11-30T14:45:00.000Z');

        expect(created.id, 405);
        expect(created.amountMl, 350);
        expect(
          created.recordedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 14, 45, 0),
        );

        // When recordedAt is omitted, recorded_at is not sent in the payload.
        adapter.requests.clear();
        final createdNow = await service.addWater(amountMl: 250);
        final omittedBody =
            adapter.requests.single.data as Map<String, dynamic>;
        expect(omittedBody['amount_ml'], 250);
        expect(omittedBody.containsKey('recorded_at'), isFalse);
        expect(createdNow.amountMl, 250);
      },
    );

    test('deleteWater sends DELETE /health-logs/water/{id} and handles 204 No Content', () async {
      final adapter = _StubHttpClientAdapter((options) => _emptyBody(204));
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.deleteWater(405);

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'DELETE');
      expect(req.path, '/health-logs/water/405');
      expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
    });

    test(
      'getDailySummary sends GET /health-logs/water/daily?date=YYYY-MM-DD and uses backend goal_ml and entries count',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'total_ml': 1500,
            'goal_ml': 2500,
            'percent': 60.0,
            'remaining_ml': 1000,
            'entries': [
              {
                'id': 1,
                'amount_ml': 500,
                'recorded_at': '2026-11-30T08:00:00Z',
              },
              {
                'id': 2,
                'amount_ml': 500,
                'recorded_at': '2026-11-30T11:00:00Z',
              },
              {
                'id': 3,
                'amount_ml': 500,
                'recorded_at': '2026-11-30T15:00:00Z',
              },
            ],
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getDailySummary();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/water/daily');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['date'], '2026-11-30');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);

        expect(summary.totalMl, 1500);
        // Uses backend goal_ml (2500), NOT hardcoded 2000.
        expect(summary.goalMl, 2500);
        expect(summary.logsCount, 3);
        expect(summary.progress, closeTo(0.6, 0.0001));
        expect(summary.percentOfGoal, closeTo(60.0, 0.0001));
      },
    );

    test(
      'getDailySummary safely handles null percent, null remaining_ml, zero goal_ml, and empty entries',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'total_ml': 750,
            'goal_ml': 0,
            'percent': null,
            'remaining_ml': null,
            'entries': <dynamic>[],
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getDailySummary();

        expect(summary.totalMl, 750);
        expect(summary.goalMl, 0);
        expect(summary.logsCount, 0);
        expect(summary.progress, 0.0);
        expect(summary.percentOfGoal, 0.0);

        // When goal_ml itself is null, falls back to WaterDailySummary.defaultGoalMl.
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'total_ml': 0,
            'goal_ml': null,
            'percent': null,
            'remaining_ml': null,
            'entries': <dynamic>[],
          }, 200);
        });

        final fallbackSummary = await service.getDailySummary();
        expect(fallbackSummary.totalMl, 0);
        expect(fallbackSummary.goalMl, WaterDailySummary.defaultGoalMl);
        expect(fallbackSummary.logsCount, 0);
      },
    );

    test('HTTP 429 maps to friendly rate-limit ApiException without clearing tokens or expiring session', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody(
          {'error': 'Rate limit exceeded: 60 per 1 minute'},
          429,
        );
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => service.getTodayLogs(),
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
              'amount_ml': 250,
              'recorded_at': '2026-11-30T07:00:00Z',
            },
          ], 200);
        }
        return _jsonBody({'detail': 'Token has expired.'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(1));
      expect(logs.single.amountMl, 250);
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

      // 2. 401 -> refresh 401 -> expires session and surfaces 401 ApiException
      final refreshRevokedAdapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Session revoked'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshRevokedAdapter;

      await expectLater(
        () => service.deleteWater(1),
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

    test('Integrates cleanly with unchanged WaterProvider lifecycle', () async {
      final stored = <Map<String, dynamic>>[];
      const backendGoalMl = 2400;

      final adapter = _StubHttpClientAdapter((options) {
        if (options.method == 'POST' && options.path == '/health-logs/water') {
          final body = options.data as Map<String, dynamic>;
          final created = <String, dynamic>{
            'id': 1,
            'amount_ml': body['amount_ml'],
            'recorded_at': '2026-11-30T08:00:00Z',
          };
          stored.insert(0, created);
          return _jsonBody(created, 200);
        }
        if (options.method == 'DELETE' &&
            options.path == '/health-logs/water/1') {
          stored.removeWhere((item) => item['id'] == 1);
          return _emptyBody(204);
        }
        if (options.path == '/health-logs/water/daily') {
          final total = stored.fold<int>(
            0,
            (sum, item) => sum + (item['amount_ml'] as int),
          );
          return _jsonBody({
            'date': '2026-11-30',
            'total_ml': total,
            'goal_ml': backendGoalMl,
            'percent': total / backendGoalMl * 100.0,
            'remaining_ml':
                backendGoalMl - total > 0 ? backendGoalMl - total : 0,
            'entries': stored,
          }, 200);
        }
        return _jsonBody(stored, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = WaterProvider(service);
      await provider.loadToday();
      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.summary.goalMl, backendGoalMl);

      final added = await provider.addWater(400);
      expect(added, isTrue);
      expect(provider.todayLogs, hasLength(1));
      expect(provider.recentLogs, hasLength(1));
      expect(provider.latestLog?.amountMl, 400);
      expect(provider.summary.totalMl, 400);
      expect(provider.summary.goalMl, backendGoalMl);
      expect(provider.summary.logsCount, 1);

      final deleted = await provider.deleteWater(1);
      expect(deleted, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.summary.totalMl, 0);
      expect(provider.summary.logsCount, 0);
    });
  });

  group('ServiceRegistry & MyApp WaterProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test('ServiceRegistry marks AppModule.water as integrated alongside auth, passwordReset, and glucose', () {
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
          AppModule.water,
        ]),
      );
    });

    test('Live configuration selects ApiWaterService while mock flags fall back to MockWaterService', () {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(liveRegistry.useReal(AppModule.water), isTrue);
      expect(liveRegistry.waterService(), isA<ApiWaterService>());

      final globalMockRegistry = ServiceRegistry.forTesting(
        useMocks: true,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(globalMockRegistry.useReal(AppModule.water), isFalse);
      expect(globalMockRegistry.waterService(), isA<MockWaterService>());

      final moduleMockRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (module) => module == AppModule.water,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(moduleMockRegistry.useReal(AppModule.water), isFalse);
      expect(moduleMockRegistry.waterService(), isA<MockWaterService>());
      expect(moduleMockRegistry.authService(), isA<AuthService>());
      expect(
        moduleMockRegistry.passwordResetService(),
        isA<ApiPasswordResetService>(),
      );
      expect(moduleMockRegistry.glucoseService(), isA<ApiGlucoseService>());
    });

    testWidgets('MyApp exposes injected registry-backed WaterProvider', (tester) async {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      final authProvider = AuthProvider(liveRegistry.authService());
      await authProvider.initialize();
      final injectedWaterProvider =
          WaterProvider(liveRegistry.waterService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          waterProvider: injectedWaterProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<WaterProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedWaterProvider));
    });
  });
}
