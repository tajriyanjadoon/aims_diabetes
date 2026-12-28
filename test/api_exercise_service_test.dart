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
import 'package:aims_diabetes/models/exercise_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/exercise_provider.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_exercise_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiExerciseService] through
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
  group('ApiExerciseService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiExerciseService service;

    // Fixed local clock: Wednesday, 2026-12-02 18:00 local time.
    final fixedNow = DateTime(2026, 12, 2, 18, 0);

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiExerciseService(
        apiClient,
        clock: () => fixedNow,
      );
    });

    test('intensityToApi and intensityToDisplay map all values bidirectionally', () {
      expect(ApiExerciseService.intensityToApi('Low'), 'low');
      expect(ApiExerciseService.intensityToApi('Moderate'), 'moderate');
      expect(ApiExerciseService.intensityToApi('High'), 'high');
      expect(ApiExerciseService.intensityToApi('  high  '), 'high');
      expect(ApiExerciseService.intensityToApi(''), isNull);
      expect(ApiExerciseService.intensityToApi(null), isNull);
      expect(ApiExerciseService.intensityToApi('extreme'), isNull);

      expect(ApiExerciseService.intensityToDisplay('low'), 'Low');
      expect(ApiExerciseService.intensityToDisplay('moderate'), 'Moderate');
      expect(ApiExerciseService.intensityToDisplay('high'), 'High');
      expect(ApiExerciseService.intensityToDisplay('HIGH'), 'High');
      expect(ApiExerciseService.intensityToDisplay(null), 'Moderate');
      expect(ApiExerciseService.intensityToDisplay('  '), 'Moderate');
      expect(ApiExerciseService.intensityToDisplay('Custom'), 'Custom');
    });

    test(
      'getTodayLogs sends GET /health-logs/exercise?date=YYYY-MM-DD with Bearer + tz_offset and maps intensity + UTC timestamps',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 202,
              'activity': 'Run',
              'duration_min': 30,
              'calories': 285.0,
              'intensity': 'high',
              'notes': null,
              'performed_at': '2026-12-02T11:30:00Z',
            },
            {
              'id': 201,
              'activity': 'Yoga',
              'duration_min': 20,
              'calories': null,
              'intensity': 'low',
              'notes': 'Morning stretch',
              'performed_at': '2026-12-02T07:15:00',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final logs = await service.getTodayLogs();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/exercise');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['date'], '2026-12-02');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('days'), isFalse);

        expect(logs, hasLength(2));
        expect(logs[0].id, 202);
        expect(logs[0].userId, '');
        expect(logs[0].activity, 'Run');
        expect(logs[0].durationMin, 30);
        expect(logs[0].calories, 285);
        expect(logs[0].intensity, 'High');
        expect(logs[0].performedAt.isUtc, isFalse);
        expect(
          logs[0].performedAt.toUtc(),
          DateTime.utc(2026, 12, 2, 11, 30, 0),
        );

        expect(logs[1].id, 201);
        expect(logs[1].activity, 'Yoga');
        expect(logs[1].durationMin, 20);
        expect(logs[1].calories, isNull);
        expect(logs[1].intensity, 'Low');
        expect(
          logs[1].performedAt.toUtc(),
          DateTime.utc(2026, 12, 2, 7, 15, 0),
        );
      },
    );

    test(
      'getRecentLogs sends GET /health-logs/exercise?days=7 with Bearer + tz_offset and maps multi-day entries',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 302,
              'activity': 'Walk',
              'duration_min': 25,
              'calories': 120,
              'intensity': 'moderate',
              'performed_at': '2026-12-02T09:00:00Z',
            },
            {
              'id': 301,
              'activity': 'Cycle',
              'duration_min': 40,
              'calories': 310,
              'intensity': 'high',
              'performed_at': '2026-11-30T16:00:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final logs = await service.getRecentLogs();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/exercise');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['days'], ApiExerciseService.defaultRecentDays);
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('date'), isFalse);

        expect(logs, hasLength(2));
        expect(logs[0].intensity, 'Moderate');
        expect(logs[1].intensity, 'High');
        expect(
          logs[1].performedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 16, 0, 0),
        );
      },
    );

    test(
      'addWorkout sends POST /health-logs/exercise with lowercase intensity slug, optional calories/performed_at, and maps Title Case response',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          final body = options.data as Map<String, dynamic>;
          return _jsonBody({
            'id': 405,
            'activity': body['activity'],
            'duration_min': body['duration_min'],
            'calories': body['calories'],
            'intensity': body['intensity'],
            'notes': null,
            'performed_at': body['performed_at'] ?? '2026-12-02T15:00:00Z',
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final performedLocal = DateTime.utc(2026, 12, 2, 14, 45).toLocal();
        final created = await service.addWorkout(
          activity: '  Run  ',
          durationMin: 35,
          calories: 320,
          intensity: 'High',
          performedAt: performedLocal,
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/health-logs/exercise');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        final sentBody = req.data as Map<String, dynamic>;
        expect(sentBody['activity'], 'Run');
        expect(sentBody['duration_min'], 35);
        expect(sentBody['calories'], 320);
        expect(sentBody['intensity'], 'high');
        expect(sentBody['performed_at'], '2026-12-02T14:45:00.000Z');

        expect(created.id, 405);
        expect(created.activity, 'Run');
        expect(created.durationMin, 35);
        expect(created.calories, 320);
        expect(created.intensity, 'High');
        expect(
          created.performedAt.toUtc(),
          DateTime.utc(2026, 12, 2, 14, 45, 0),
        );

        // Optional calories & performedAt omitted cleanly when null.
        adapter.requests.clear();
        final createdMinimal = await service.addWorkout(
          activity: 'Yoga',
          durationMin: 15,
          intensity: 'Low',
        );
        final minimalBody =
            adapter.requests.single.data as Map<String, dynamic>;
        expect(minimalBody['activity'], 'Yoga');
        expect(minimalBody['duration_min'], 15);
        expect(minimalBody['intensity'], 'low');
        expect(minimalBody.containsKey('calories'), isFalse);
        expect(minimalBody.containsKey('performed_at'), isFalse);
        expect(createdMinimal.intensity, 'Low');
        expect(createdMinimal.calories, isNull);
      },
    );

    test('deleteWorkout sends DELETE /health-logs/exercise/{id} and handles 204 No Content', () async {
      final adapter = _StubHttpClientAdapter((options) => _emptyBody(204));
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.deleteWorkout(405);

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'DELETE');
      expect(req.path, '/health-logs/exercise/405');
      expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
    });

    test(
      'getSummary maps /weekly-summary (backend goal_minutes, Mon-Sun by_day) + today totals without hardcoding 150',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/health-logs/exercise/weekly-summary') {
            return _jsonBody({
              'week_start': '2026-11-30',
              'week_end': '2026-12-06',
              'total_minutes': 135,
              'goal_minutes': 210, // Custom backend goal -> 30 min/day
              'goal_percent': 64.3,
              'active_days': 3,
              'sessions': 4,
              'calories': 780.5,
              'by_day': [
                {'date': '2026-11-30', 'minutes': 45}, // Mon
                {'date': '2026-12-01', 'minutes': 0}, // Tue
                {'date': '2026-12-02', 'minutes': 50}, // Wed (today)
                {'date': '2026-12-03', 'minutes': 40}, // Thu
                {'date': '2026-12-04', 'minutes': 0}, // Fri
                {'date': '2026-12-05', 'minutes': 0}, // Sat
                {'date': '2026-12-06', 'minutes': 0}, // Sun
              ],
            }, 200);
          }
          return _jsonBody([
            {
              'id': 2,
              'activity': 'Walk',
              'duration_min': 30,
              'calories': 140.0,
              'intensity': 'moderate',
              'performed_at': '2026-12-02T10:00:00Z',
            },
            {
              'id': 1,
              'activity': 'Yoga',
              'duration_min': 20,
              'calories': 70.0,
              'intensity': 'low',
              'performed_at': '2026-12-02T07:00:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getSummary();

        expect(adapter.requests, hasLength(2));
        final weeklyReq = adapter.requests[0];
        expect(weeklyReq.method, 'GET');
        expect(weeklyReq.path, '/health-logs/exercise/weekly-summary');
        expect(weeklyReq.queryParameters['week'], '2026-12-02');
        expect(weeklyReq.queryParameters.containsKey('tz_offset'), isTrue);

        final todayReq = adapter.requests[1];
        expect(todayReq.method, 'GET');
        expect(todayReq.path, '/health-logs/exercise');
        expect(todayReq.queryParameters['date'], '2026-12-02');
        expect(todayReq.queryParameters.containsKey('tz_offset'), isTrue);

        expect(summary.todayMinutes, 50);
        expect(summary.todayCalories, 210);
        expect(summary.todayCount, 2);
        expect(summary.weeklyTotalMinutes, 135);
        // Derived from backend goal_minutes (210 / 7 = 30), NOT hardcoded 60 or 150.
        expect(summary.dailyGoalMinutes, 30);
        expect(summary.goalMet, isTrue);

        // 7 Mon..Sun points with Wednesday 2026-12-02 highlighted as isToday
        expect(summary.weeklySeries, hasLength(7));
        expect(
          summary.weeklySeries.map((p) => p.dayLabel).toList(),
          ['M', 'T', 'W', 'T', 'F', 'S', 'S'],
        );
        expect(
          summary.weeklySeries.map((p) => p.totalMinutes).toList(),
          [45, 0, 50, 40, 0, 0, 0],
        );
        expect(summary.weeklySeries[2].date, DateTime(2026, 12, 2));
        expect(summary.weeklySeries[2].isToday, isTrue);
        expect(summary.weeklySeries[0].isToday, isFalse);
      },
    );

    test(
      'getSummary safely handles null goal_percent, zero goal_minutes, and null goal_minutes fallback',
      () async {
        // 1. goal_minutes = 0, goal_percent = null
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/health-logs/exercise/weekly-summary') {
            return _jsonBody({
              'week_start': '2026-11-30',
              'week_end': '2026-12-06',
              'total_minutes': 0,
              'goal_minutes': 0,
              'goal_percent': null,
              'active_days': 0,
              'sessions': 0,
              'calories': 0.0,
              'by_day': <dynamic>[],
            }, 200);
          }
          return _jsonBody(<dynamic>[], 200);
        });

        final zeroGoalSummary = await service.getSummary();
        expect(zeroGoalSummary.dailyGoalMinutes, 0);
        expect(zeroGoalSummary.progress, 0.0);
        expect(zeroGoalSummary.goalMet, isFalse);
        expect(zeroGoalSummary.weeklySeries, isEmpty);

        // 2. goal_minutes = null -> falls back to ExerciseSummary.defaultDailyGoalMinutes
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/health-logs/exercise/weekly-summary') {
            return _jsonBody({
              'week_start': '2026-11-30',
              'week_end': '2026-12-06',
              'total_minutes': 0,
              'goal_minutes': null,
              'goal_percent': null,
              'active_days': 0,
              'sessions': 0,
              'calories': 0.0,
              'by_day': <dynamic>[],
            }, 200);
          }
          return _jsonBody(<dynamic>[], 200);
        });

        final fallbackSummary = await service.getSummary();
        expect(
          fallbackSummary.dailyGoalMinutes,
          ExerciseSummary.defaultDailyGoalMinutes,
        );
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
              'activity': 'Walk',
              'duration_min': 20,
              'calories': 95,
              'intensity': 'low',
              'performed_at': '2026-12-02T07:00:00Z',
            },
          ], 200);
        }
        return _jsonBody({'detail': 'Token has expired.'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

      final logs = await service.getTodayLogs();
      expect(logs, hasLength(1));
      expect(logs.single.activity, 'Walk');
      expect(logs.single.intensity, 'Low');
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

      // 2. 401 -> refresh 401 -> expires session and surfaces 401 ApiException
      final refreshRevokedAdapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Session revoked'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = refreshRevokedAdapter;

      await expectLater(
        () => service.deleteWorkout(1),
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

    test('Integrates cleanly with unchanged ExerciseProvider lifecycle', () async {
      final stored = <Map<String, dynamic>>[];
      const backendWeeklyGoal = 280; // 40 min/day

      final adapter = _StubHttpClientAdapter((options) {
        if (options.method == 'POST' &&
            options.path == '/health-logs/exercise') {
          final body = options.data as Map<String, dynamic>;
          final created = <String, dynamic>{
            'id': 1,
            'activity': body['activity'],
            'duration_min': body['duration_min'],
            'calories': body['calories'],
            'intensity': body['intensity'],
            'performed_at': '2026-12-02T08:00:00Z',
          };
          stored.insert(0, created);
          return _jsonBody(created, 200);
        }
        if (options.method == 'DELETE' &&
            options.path == '/health-logs/exercise/1') {
          stored.removeWhere((item) => item['id'] == 1);
          return _emptyBody(204);
        }
        if (options.path == '/health-logs/exercise/weekly-summary') {
          final total = stored.fold<int>(
            0,
            (sum, item) => sum + (item['duration_min'] as int),
          );
          return _jsonBody({
            'week_start': '2026-11-30',
            'week_end': '2026-12-06',
            'total_minutes': total,
            'goal_minutes': backendWeeklyGoal,
            'goal_percent': total / backendWeeklyGoal * 100.0,
            'active_days': total > 0 ? 1 : 0,
            'sessions': stored.length,
            'calories': stored.fold<int>(
              0,
              (sum, item) => sum + ((item['calories'] as int?) ?? 0),
            ),
            'by_day': [
              {'date': '2026-11-30', 'minutes': 0},
              {'date': '2026-12-01', 'minutes': 0},
              {'date': '2026-12-02', 'minutes': total},
              {'date': '2026-12-03', 'minutes': 0},
              {'date': '2026-12-04', 'minutes': 0},
              {'date': '2026-12-05', 'minutes': 0},
              {'date': '2026-12-06', 'minutes': 0},
            ],
          }, 200);
        }
        return _jsonBody(stored, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = ExerciseProvider(service);
      await provider.loadToday();
      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.summary.dailyGoalMinutes, 40);

      final added = await provider.addWorkout(
        activity: 'Run',
        durationMin: 30,
        calories: 250,
        intensity: 'High',
      );
      expect(added, isTrue);
      expect(provider.todayLogs, hasLength(1));
      expect(provider.todayLogs.single.intensity, 'High');
      expect(provider.summary.todayMinutes, 30);
      expect(provider.summary.todayCalories, 250);
      expect(provider.summary.weeklyTotalMinutes, 30);

      final deleted = await provider.deleteWorkout(1);
      expect(deleted, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.summary.todayMinutes, 0);
      expect(provider.summary.weeklyTotalMinutes, 0);
    });
  });

  group('ServiceRegistry & MyApp ExerciseProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.exercise as integrated alongside auth, passwordReset, glucose, and water',
      () {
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
            AppModule.exercise,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiExerciseService while mock flags fall back to MockExerciseService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
        );
        expect(liveRegistry.useReal(AppModule.exercise), isTrue);
        expect(liveRegistry.exerciseService(), isA<ApiExerciseService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
        );
        expect(globalMockRegistry.useReal(AppModule.exercise), isFalse);
        expect(
          globalMockRegistry.exerciseService(),
          isA<MockExerciseService>(),
        );

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.exercise,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
        );
        expect(moduleMockRegistry.useReal(AppModule.exercise), isFalse);
        expect(
          moduleMockRegistry.exerciseService(),
          isA<MockExerciseService>(),
        );
        expect(moduleMockRegistry.authService(), isA<AuthService>());
        expect(
          moduleMockRegistry.passwordResetService(),
          isA<ApiPasswordResetService>(),
        );
        expect(moduleMockRegistry.glucoseService(), isA<ApiGlucoseService>());
        expect(moduleMockRegistry.waterService(), isA<ApiWaterService>());
      },
    );

    testWidgets('MyApp exposes injected registry-backed ExerciseProvider', (tester) async {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      final authProvider = AuthProvider(liveRegistry.authService());
      await authProvider.initialize();
      final injectedExerciseProvider =
          ExerciseProvider(liveRegistry.exerciseService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          exerciseProvider: injectedExerciseProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<ExerciseProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedExerciseProvider));
    });
  });
}
