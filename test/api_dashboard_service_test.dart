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
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/services/api_dashboard_service.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_meal_service.dart';
import 'package:aims_diabetes/services/api_notification_service.dart';
import 'package:aims_diabetes/services/api_risk_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/password_reset_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiDashboardService] through
/// the real [ApiClient] + [Dio] request/auth/error pipeline.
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

Map<String, dynamic> _fullDashboardJson() => <String, dynamic>{
      'date': '2026-11-30',
      'user': {'id': 7, 'name': 'Sara Ahmed', 'photo_url': null},
      'glucose': {
        'latest': {
          'id': 41,
          'glucose_value': 114.5,
          'measurement_type': 'fasting',
          'status': 'normal',
          'recorded_at': '2026-11-30T07:30:00Z',
        },
        'unit': 'mg/dL',
        'target_min': 70,
        'target_max': 140,
        'sparkline': [108.0, 112.0, null, 118.5, 110.0, 115.0, 114.5],
        'last_7_days': {'count': 6, 'avg': 113.0},
      },
      'water': {'total_ml': 1500, 'goal_ml': 2500, 'percent': 60.0},
      'exercise': {
        'today_minutes': 35,
        'today_calories': 210,
        'week_minutes': 120,
        'weekly_goal_minutes': 210,
      },
      'meals': {
        'calories': 910,
        'carbs_g': 111,
        'protein_g': 68,
        'fat_g': 42,
        'meal_count': 3,
        'calorie_goal': 2000,
        'carbs_goal_g': 180,
      },
      'medications': {
        'scheduled_today': 2,
        'taken_today': 1,
        'next_dose': {'id': 9, 'name': 'Metformin', 'time': '20:00'},
      },
      'reminders': [
        {
          'type': 'medication',
          'title': 'Metformin 500 mg',
          'time': '20:00',
          'medication_id': 9,
        },
        {
          'type': 'water',
          'title': 'Drink water',
          'time': '15:30',
          'medication_id': null,
        },
      ],
      'unread_notifications': 3,
      'last_risk_assessment': {
        'id': 12,
        'assessment_type': 'CDC_PREDIABETES',
        'score': 4,
        'risk_level': 'Low',
        'assessed_at': '2026-11-28T10:00:00Z',
      },
    };

void main() {
  group('ApiDashboardService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiDashboardService service;

    final fixedNow = DateTime(2026, 11, 30, 12, 0);

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiDashboardService(apiClient, clock: () => fixedNow);
    });

    test(
      'getDashboard sends GET /dashboard with Bearer + tz_offset and maps full nested payload',
      () async {
        final adapter = _StubHttpClientAdapter(
          (options) => _jsonBody(_fullDashboardJson(), 200),
        );
        apiClient.rawDio.httpClientAdapter = adapter;

        final data = await service.getDashboard();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/dashboard');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);

        // Glucose
        expect(data.glucose, isNotNull);
        expect(data.glucose!.glucoseValue, 114.5);
        expect(data.glucose!.unit, 'mg/dL');
        expect(data.glucose!.measurementType, 'Fasting');
        expect(data.glucose!.status, 'In range');
        expect(
          data.glucose!.recordedAt?.toUtc(),
          DateTime.utc(2026, 11, 30, 7, 30, 0),
        );
        expect(data.glucose!.sparklinePoints, [108.0, 112.0, 118.5, 110.0, 115.0, 114.5]);

        // Water (mL -> L using backend goal_ml)
        expect(data.water.consumedLiters, closeTo(1.5, 0.0001));
        expect(data.water.goalLiters, closeTo(2.5, 0.0001));

        // Exercise (today_minutes + derived daily goal from weekly_goal_minutes=210 -> 30)
        expect(data.exercise.activeMinutes, 35);
        expect(data.exercise.goalMinutes, 30);

        // Medications (taken_today / scheduled_today)
        expect(data.medication.takenDoses, 1);
        expect(data.medication.totalDoses, 2);

        // Reminders
        expect(data.reminders, hasLength(2));
        expect(data.reminders[0].id, 'med_9');
        expect(data.reminders[0].category, 'medication');
        expect(data.reminders[0].title, 'Metformin 500 mg');
        expect(data.reminders[0].timeLabel, '8:00 PM');
        expect(data.reminders[1].category, 'water');
        expect(data.reminders[1].timeLabel, '3:30 PM');

        // Notifications & Risk
        expect(data.unreadNotifications, 3);
        expect(data.risk, isNotNull);
        expect(data.risk!.riskLevel, 'Low Risk');
        expect(data.risk!.assessmentName, 'CDC Risk Test');
        expect(data.risk!.score, 4);
        expect(data.risk!.maxScore, 11);
        expect(data.risk!.updatedLabel, isNotNull);
      },
    );

    test(
      'getDashboard handles null latest glucose, null last_risk_assessment, and empty reminders safely',
      () async {
        final adapter = _StubHttpClientAdapter(
          (options) => _jsonBody({
            'date': '2026-11-30',
            'user': {'id': 7, 'name': 'New User', 'photo_url': null},
            'glucose': {
              'latest': null,
              'unit': 'mg/dL',
              'target_min': 70,
              'target_max': 140,
              'sparkline': [],
              'last_7_days': {},
            },
            'water': {'total_ml': 0, 'goal_ml': 2000, 'percent': 0},
            'exercise': {
              'today_minutes': 0,
              'today_calories': 0,
              'week_minutes': 0,
              'weekly_goal_minutes': 150,
            },
            'meals': {
              'calories': 0,
              'carbs_g': 0,
              'protein_g': 0,
              'fat_g': 0,
              'meal_count': 0,
            },
            'medications': {
              'scheduled_today': 0,
              'taken_today': 0,
              'next_dose': null,
            },
            'reminders': [],
            'unread_notifications': 0,
            'last_risk_assessment': null,
          }, 200),
        );
        apiClient.rawDio.httpClientAdapter = adapter;

        final data = await service.getDashboard();

        expect(data.glucose, isNull);
        expect(data.risk, isNull);
        expect(data.reminders, isEmpty);
        expect(data.unreadNotifications, 0);
        expect(data.water.consumedLiters, 0.0);
        expect(data.water.goalLiters, 2.0);
        expect(data.exercise.activeMinutes, 0);
        expect(data.medication.totalDoses, 0);
      },
    );

    test(
      '429 Too Many Requests throws ApiException without clearing tokens or logging out',
      () async {
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Rate limit exceeded'}, 429),
        );

        await expectLater(
          service.getDashboard(),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 429)
                .having((e) => e.isRateLimited, 'isRateLimited', isTrue)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse),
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
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({
              'access_token': 'renewed_jwt_access',
              'refresh_token': 'renewed_jwt_refresh',
            }, 200);
          }
          if (options.headers['Authorization'] == 'Bearer renewed_jwt_access') {
            return _jsonBody(_fullDashboardJson(), 200);
          }
          return _jsonBody({'detail': 'Token expired'}, 401);
        });

        final data = await service.getDashboard();
        expect(data.unreadNotifications, 3);
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> expires session and clears tokens
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Session revoked'}, 401),
        );

        await expectLater(
          () => service.getDashboard(),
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

    test('Integrates cleanly with unchanged DashboardProvider lifecycle', () async {
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
        (options) => _jsonBody(_fullDashboardJson(), 200),
      );

      final provider = DashboardProvider(service);
      await provider.loadDashboard();

      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.data?.unreadNotifications, 3);
      expect(provider.data?.reminders, hasLength(2));
      expect(provider.data?.risk?.riskLevel, 'Low Risk');
    });
  });

  group('ServiceRegistry & MyApp DashboardProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.dashboard as integrated alongside all other live modules',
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
            AppModule.meal,
            AppModule.notification,
            AppModule.risk,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiDashboardService while USE_MOCKS and USE_MOCK_DASHBOARD fall back to MockDashboardService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.dashboard), isTrue);
        expect(liveRegistry.dashboardService(), isA<ApiDashboardService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.dashboard), isFalse);
        expect(
          globalMockRegistry.dashboardService(),
          isA<MockDashboardService>(),
        );

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.dashboard,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.dashboard), isFalse);
        expect(
          moduleMockRegistry.dashboardService(),
          isA<MockDashboardService>(),
        );
        expect(moduleMockRegistry.authService(), isA<AuthService>());
        expect(
          moduleMockRegistry.passwordResetService(),
          isA<ApiPasswordResetService>(),
        );
        expect(moduleMockRegistry.glucoseService(), isA<ApiGlucoseService>());
        expect(moduleMockRegistry.waterService(), isA<ApiWaterService>());
        expect(moduleMockRegistry.exerciseService(), isA<ApiExerciseService>());
        expect(moduleMockRegistry.mealService(), isA<ApiMealService>());
        expect(
          moduleMockRegistry.notificationService(),
          isA<ApiNotificationService>(),
        );
        expect(moduleMockRegistry.riskService(), isA<ApiRiskService>());
      },
    );

    testWidgets('MyApp exposes injected registry-backed DashboardProvider',
        (tester) async {
      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
        profileCache: ProfileCache(storage: fakeSecureStorage),
      );
      final authProvider = AuthProvider(liveRegistry.authService());
      await authProvider.initialize();
      final injectedDashboardProvider = DashboardProvider(
        liveRegistry.dashboardService(),
      );

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          dashboardProvider: injectedDashboardProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<DashboardProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedDashboardProvider));
    });
  });
}
