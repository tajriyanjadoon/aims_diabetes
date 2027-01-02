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
import 'package:aims_diabetes/models/analytics_model.dart';
import 'package:aims_diabetes/providers/analytics_provider.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/services/api_analytics_service.dart';
import 'package:aims_diabetes/services/api_dashboard_service.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_meal_service.dart';
import 'package:aims_diabetes/services/api_notification_service.dart';
import 'package:aims_diabetes/services/api_risk_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_analytics_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiAnalyticsService] through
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

Map<String, dynamic> _fullMonthlyAnalyticsJson({
  String month = '2026-11',
  String trend = 'improving',
  double? average = 118.4,
  double? prevAvg = 126.0,
  double? adherence = 92.5,
}) =>
    <String, dynamic>{
      'month': month,
      'days_in_month': 30,
      'days_elapsed': 24,
      'glucose': {
        'readings': 50,
        'average': average,
        'time_in_range_percent': 86.2,
        'estimated_hba1c': 5.8,
        'hypo_readings': 4,
        'hyper_readings': 3,
        'min': 65.0,
        'max': 192.0,
        'target_min': 70,
        'target_max': 140,
        'previous_month_average': prevAvg,
        'trend': trend,
        'daily': [
          {'date': '2026-11-18', 'average': 121.0},
          {'date': '2026-11-19', 'average': 117.5},
          {'date': '2026-11-20', 'average': null},
          {'date': '2026-11-21', 'average': 115.0},
          {'date': '2026-11-22', 'average': 119.0},
        ],
        'weekly': [
          {'week_start': '2026-11-02', 'average': 122.0, 'readings': 14},
          {'week_start': '2026-11-09', 'average': 119.0, 'readings': 12},
          {'week_start': '2026-11-16', 'average': 116.5, 'readings': 13},
          {'week_start': '2026-11-23', 'average': 115.0, 'readings': 11},
        ],
      },
      'nutrition': {
        'meals_logged': 66,
        'days_logged': 22,
        'avg_carbs_per_day': 152.4,
        'avg_calories_per_day': 1840.0,
      },
      'exercise': {
        'sessions': 16,
        'active_days': 18,
        'total_minutes': 540,
        'total_calories': 3200,
      },
      'water': {
        'avg_ml_per_day': 2150.0,
        'days_goal_met': 19,
        'goal_ml': 2000,
      },
      'medication_adherence_percent': adherence,
    };

void main() {
  group('ApiAnalyticsService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiAnalyticsService service;

    final fixedNow = DateTime(2026, 11, 24, 15, 0);

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiAnalyticsService(apiClient, clock: () => fixedNow);
    });

    test(
      'getSummary(month) sends GET /analytics/summary with Bearer + tz_offset and maps stats, weekly series, nutrition, exercise, water, and adherence',
      () async {
        final adapter = _StubHttpClientAdapter(
          (options) => _jsonBody(_fullMonthlyAnalyticsJson(), 200),
        );
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getSummary(
          AnalyticsPeriod.month,
          month: '2026-11',
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/analytics/summary');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['month'], '2026-11');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);

        expect(summary.period, AnalyticsPeriod.month);
        expect(summary.averageGlucose, closeTo(118.4, 0.001));
        expect(summary.timeInRangePercent, 86);
        expect(summary.lowPercent, 8); // 4/50 = 8%
        expect(summary.highPercent, 6); // 3/50 = 6%
        expect(summary.avgCarbsPerDay, 152);
        expect(summary.activeDays, 18);
        expect(summary.trendSeries, hasLength(4));
        expect(
          summary.trendSeries.map((p) => p.label).toList(),
          ['W1', 'W2', 'W3', 'W4'],
        );
        expect(summary.trendSeries.first.averageGlucose, 122.0);
        expect(summary.trendSeries.last.averageGlucose, 115.0);

        final report = service.lastMonthlyReport;
        expect(report, isNotNull);
        expect(report!.previousMonthAverage, 126.0);
        expect(report.estimatedHba1c, 5.8);
        expect(report.trend, 'improving');
        expect(report.waterAvgMlPerDay, 2150.0);
        expect(report.waterDaysGoalMet, 19);
        expect(report.waterGoalMl, 2000);
        expect(report.medicationAdherencePercent, 92.5);
      },
    );

    test(
      'computes Low/High TIR breakdown from readings, hypo_readings, and hyper_readings (8 readings, 0 hypo, 6 hyper, 25% in-range)',
      () async {
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({
            'month': '2026-11',
            'days_in_month': 30,
            'days_elapsed': 24,
            'glucose': {
              'readings': 8,
              'average': 185.0,
              'time_in_range_percent': 25.0,
              'estimated_hba1c': 8.1,
              'hypo_readings': 0,
              'hyper_readings': 6,
              'min': 112.0,
              'max': 245.0,
              'target_min': 70,
              'target_max': 140,
              'previous_month_average': null,
              'trend': 'insufficient_data',
              'daily': [
                {'date': '2026-11-24', 'average': 185.0},
              ],
              'weekly': [
                {'week_start': '2026-11-23', 'average': 185.0, 'readings': 8},
              ],
            },
            'nutrition': {
              'meals_logged': 4,
              'days_logged': 2,
              'avg_carbs_per_day': 160.0,
              'avg_calories_per_day': 1900.0,
            },
            'exercise': {
              'sessions': 1,
              'active_days': 1,
              'total_minutes': 30,
              'total_calories': 200,
            },
            'water': {
              'avg_ml_per_day': 1500.0,
              'days_goal_met': 0,
              'goal_ml': 2000,
            },
            'medication_adherence_percent': null,
          }, 200),
        );

        final summary = await service.getSummary(AnalyticsPeriod.month);

        expect(summary.lowPercent, 0);
        expect(summary.timeInRangePercent, 25);
        expect(summary.highPercent, 75);
        expect(summary.averageGlucose, 185.0);
      },
    );

    test(
      'getSummary handles all trend values and null averages / null adherence safely',
      () async {
        for (final trend in const [
          'improving',
          'stable',
          'worsening',
          'insufficient_data',
        ]) {
          apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
            (options) => _jsonBody({
              'month': '2026-11',
              'days_in_month': 30,
              'days_elapsed': 10,
              'glucose': {
                'readings': 0,
                'average': null,
                'time_in_range_percent': null,
                'estimated_hba1c': null,
                'hypo_readings': 0,
                'hyper_readings': 0,
                'min': null,
                'max': null,
                'target_min': 70,
                'target_max': 140,
                'previous_month_average': null,
                'trend': trend,
                'daily': [],
                'weekly': [],
              },
              'nutrition': {
                'meals_logged': 0,
                'days_logged': 0,
                'avg_carbs_per_day': null,
                'avg_calories_per_day': null,
              },
              'exercise': {
                'sessions': 0,
                'active_days': 0,
                'total_minutes': 0,
                'total_calories': 0,
              },
              'water': {
                'avg_ml_per_day': null,
                'days_goal_met': 0,
                'goal_ml': 2000,
              },
              'medication_adherence_percent': null,
            }, 200),
          );

          final summary = await service.getSummary(AnalyticsPeriod.month);
          expect(summary.isEmpty, isTrue);
          expect(summary.averageGlucose, 0.0);
          expect(summary.timeInRangePercent, 0);
          expect(summary.lowPercent, 0);
          expect(summary.highPercent, 0);
          expect(summary.avgCarbsPerDay, 0);
          expect(summary.activeDays, 0);
          expect(summary.trendSeries, isEmpty);

          final report = service.lastMonthlyReport!;
          expect(report.trend, trend);
          expect(report.averageGlucose, isNull);
          expect(report.previousMonthAverage, isNull);
          expect(report.medicationAdherencePercent, isNull);
        }
      },
    );

    test(
      'getSummary(week) uses daily series and getSummary(threeMonths) queries the 3 YYYY-MM months',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          final monthParam = (options.queryParameters['month'] as String?) ?? '2026-11';
          final avg = switch (monthParam) {
            '2026-09' => 126.0,
            '2026-10' => 121.0,
            _ => 118.0,
          };
          return _jsonBody(
            _fullMonthlyAnalyticsJson(month: monthParam, average: avg),
            200,
          );
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        // Week omits month param and uses non-null daily points (4 of 5)
        final weekSummary = await service.getSummary(AnalyticsPeriod.week);
        expect(adapter.requests.single.queryParameters.containsKey('month'), isFalse);
        expect(weekSummary.period, AnalyticsPeriod.week);
        expect(weekSummary.trendSeries, hasLength(4));

        // 3 months fetches 2026-09, 2026-10, 2026-11
        adapter.requests.clear();
        final threeMonth = await service.getSummary(AnalyticsPeriod.threeMonths);
        expect(
          adapter.requests.map((r) => r.queryParameters['month']).toList(),
          ['2026-09', '2026-10', '2026-11'],
        );
        expect(threeMonth.period, AnalyticsPeriod.threeMonths);
        expect(threeMonth.trendSeries.map((p) => p.label).toList(), ['M1', 'M2', 'M3']);
        expect(threeMonth.trendSeries.map((p) => p.averageGlucose).toList(), [126.0, 121.0, 118.0]);
        expect(threeMonth.activeDays, 54);
      },
    );

    test(
      '429 Too Many Requests throws ApiException without clearing tokens or logging out',
      () async {
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Rate limit exceeded'}, 429),
        );

        await expectLater(
          service.getSummary(AnalyticsPeriod.month),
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
            return _jsonBody(_fullMonthlyAnalyticsJson(), 200);
          }
          return _jsonBody({'detail': 'Token expired'}, 401);
        });

        final summary = await service.getSummary(AnalyticsPeriod.month);
        expect(summary.timeInRangePercent, 86);
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> expires session and clears tokens
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Session revoked'}, 401),
        );

        await expectLater(
          () => service.getSummary(AnalyticsPeriod.month),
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

    test('Integrates cleanly with unchanged AnalyticsProvider lifecycle', () async {
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
        (options) => _jsonBody(_fullMonthlyAnalyticsJson(), 200),
      );

      final provider = AnalyticsProvider(service);
      await provider.loadInitial();

      expect(provider.hasLoaded, isTrue);
      expect(provider.errorMessage, isNull);
      expect(provider.summary?.timeInRangePercent, 86);
      expect(provider.summary?.avgCarbsPerDay, 152);
    });
  });

  group('ServiceRegistry & MyApp AnalyticsProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.analytics as integrated alongside all other live modules',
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
            AppModule.analytics,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiAnalyticsService while USE_MOCKS and USE_MOCK_ANALYTICS fall back to MockAnalyticsService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.analytics), isTrue);
        expect(liveRegistry.analyticsService(), isA<ApiAnalyticsService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.analytics), isFalse);
        expect(
          globalMockRegistry.analyticsService(),
          isA<MockAnalyticsService>(),
        );

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.analytics,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.analytics), isFalse);
        expect(
          moduleMockRegistry.analyticsService(),
          isA<MockAnalyticsService>(),
        );
        expect(moduleMockRegistry.authService(), isA<AuthService>());
        expect(
          moduleMockRegistry.passwordResetService(),
          isA<ApiPasswordResetService>(),
        );
        expect(moduleMockRegistry.dashboardService(), isA<ApiDashboardService>());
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

    testWidgets('MyApp exposes injected registry-backed AnalyticsProvider',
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
      final injectedAnalyticsProvider = AnalyticsProvider(
        liveRegistry.analyticsService(),
      );

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          analyticsProvider: injectedAnalyticsProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<AnalyticsProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedAnalyticsProvider));
    });
  });
}
