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
import 'package:aims_diabetes/models/risk_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/risk_provider.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_meal_service.dart';
import 'package:aims_diabetes/services/api_risk_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_risk_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiRiskService] through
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

const Map<String, String> _sampleCdcAnswers = <String, String>{
  'q1_age': 'age_50_59',
  'q2_sex': 'sex_man',
  'q3_gestational': 'gestational_no',
  'q4_family_history': 'family_yes',
  'q5_high_bp': 'bp_yes',
  'q6_activity': 'active_yes',
  'q7_bmi': 'bmi_overweight',
};

Map<String, dynamic> _sampleCdcResultJson({int? id = 19}) => <String, dynamic>{
      'id': ?id,
      'assessment_type': 'CDC_PREDIABETES',
      'score': 6,
      'max_score': 11,
      'risk_level': 'Moderate',
      'at_risk': true,
      'bmi': 27.5,
      'factors': const [
        {
          'key': 'age',
          'question': 'How old are you?',
          'answer': '50 – 59',
          'points': 2,
          'max_points': 3,
        },
        {
          'key': 'sex',
          'question': 'Are you a man or a woman?',
          'answer': 'Man',
          'points': 1,
          'max_points': 1,
        },
        {
          'key': 'gestational_diabetes',
          'question': 'Gestational diabetes?',
          'answer': 'No',
          'points': 0,
          'max_points': 1,
        },
        {
          'key': 'family_history',
          'question': 'Family history?',
          'answer': 'Yes',
          'points': 1,
          'max_points': 1,
        },
        {
          'key': 'high_blood_pressure',
          'question': 'High blood pressure?',
          'answer': 'Yes',
          'points': 1,
          'max_points': 1,
        },
        {
          'key': 'physically_active',
          'question': 'Physically active?',
          'answer': 'Yes',
          'points': 0,
          'max_points': 1,
        },
        {
          'key': 'bmi',
          'question': 'Weight category?',
          'answer': 'Overweight (25 – 29.9)',
          'points': 1,
          'max_points': 3,
        },
      ],
      'summary': 'Your CDC score meets the screening threshold (5+).',
      'recommendations': const [
        'Discuss an HbA1c test with your doctor.',
        'Aim for 150 minutes of moderate activity weekly.',
      ],
      'assessed_at': '2026-11-30T14:20:00Z',
    };

void main() {
  group('ApiRiskService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiRiskService service;

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiRiskService(apiClient);
    });

    test('sexToApi normalizes UI labels and option IDs to lowercase slugs', () {
      expect(ApiRiskService.sexToApi('sex_man'), 'male');
      expect(ApiRiskService.sexToApi('Man'), 'male');
      expect(ApiRiskService.sexToApi('Male'), 'male');
      expect(ApiRiskService.sexToApi('male'), 'male');
      expect(ApiRiskService.sexToApi('sex_woman'), 'female');
      expect(ApiRiskService.sexToApi('Woman'), 'female');
      expect(ApiRiskService.sexToApi('Female'), 'female');
      expect(ApiRiskService.sexToApi('female'), 'female');
      expect(ApiRiskService.sexToApi(''), isNull);
      expect(ApiRiskService.sexToApi(null), isNull);
    });

    test(
      'scoreAnswers posts CDCRiskInput to POST /risk-assessment/cdc with lowercase sex and save=false, and maps CDCRiskResult',
      () async {
        final adapter = _StubHttpClientAdapter(
          (options) => _jsonBody(_sampleCdcResultJson(id: null), 200),
        );
        apiClient.rawDio.httpClientAdapter = adapter;

        final result = await service.scoreAnswers(_sampleCdcAnswers);

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/risk-assessment/cdc');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        final body = req.data as Map<String, dynamic>;
        expect(body, <String, dynamic>{
          'age': 55,
          'sex': 'male',
          'gestational_diabetes': false,
          'family_history': true,
          'high_blood_pressure': true,
          'physically_active': true,
          'bmi': 27.5,
          'asian_american': false,
          'save': false,
        });

        expect(result.id, 0);
        expect(result.score, 6);
        expect(result.maxScore, 11);
        expect(result.riskLevel, RiskLevel.moderate);
        expect(result.atRisk, isTrue);
        expect(result.summary, contains('screening threshold'));
        expect(result.recommendations, hasLength(2));
        expect(result.factors, hasLength(7));
        expect(result.factors.first.factorKey, 'age');
        expect(result.factors.first.label, 'Age');
        expect(result.factors.first.selectedOptionLabel, '50 – 59');
        expect(result.factors.first.points, 2);
        expect(result.assessedAt.isUtc, isFalse);
        expect(
          result.assessedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 14, 20, 0),
        );
      },
    );

    test(
      'saveResult posts CDCRiskInput with save=true and returns persisted RiskResult with id',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          final body = options.data as Map<String, dynamic>;
          final isSaved = body['save'] == true;
          return _jsonBody(_sampleCdcResultJson(id: isSaved ? 42 : null), 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final preview = await service.scoreAnswers(<String, String>{
          ..._sampleCdcAnswers,
          'q2_sex': 'sex_woman',
          'q3_gestational': 'gestational_yes',
        });
        final saved = await service.saveResult(preview);

        expect(adapter.requests, hasLength(2));
        final saveReq = adapter.requests.last;
        expect(saveReq.method, 'POST');
        expect(saveReq.path, '/risk-assessment/cdc');
        final saveBody = saveReq.data as Map<String, dynamic>;
        expect(saveBody['sex'], 'female');
        expect(saveBody['gestational_diabetes'], isTrue);
        expect(saveBody['save'], isTrue);
        expect(saved.id, 42);
      },
    );

    test(
      'getHistory & getLatestResult send GET /risk-assessment/history and map records newest-first with null safety',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 10,
              'assessment_type': 'ADA_FINDRISC',
              'risk_score': 3.2,
              'risk_level': 'Low',
              'summary': 'Lower risk',
              'recommendations': null,
              'created_at': '2026-11-20T09:00:00Z',
            },
            _sampleCdcResultJson(id: 19),
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final history = await service.getHistory();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/risk-assessment/history');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        expect(history, hasLength(2));
        // Sorted newest-first: id 19 (Nov 30) -> id 10 (Nov 20)
        expect(history[0].id, 19);
        expect(history[0].score, 6);
        expect(history[0].riskLevel, RiskLevel.moderate);
        expect(history[0].factors, hasLength(7));

        expect(history[1].id, 10);
        expect(history[1].score, 3);
        expect(history[1].riskLevel, RiskLevel.low);
        expect(history[1].atRisk, isFalse);
        expect(history[1].factors, isEmpty);
        expect(history[1].recommendations, isEmpty);

        final latest = await service.getLatestResult();
        expect(latest?.id, 19);

        // Empty history returns null for getLatestResult()
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody(const [], 200),
        );
        expect(await service.getLatestResult(), isNull);
      },
    );

    test(
      '429 Too Many Requests throws ApiException without clearing tokens or logging out',
      () async {
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Rate limit exceeded'}, 429),
        );

        await expectLater(
          service.getHistory(),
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
        // 1. 401 -> refresh 200 -> retried request succeeds
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({
              'access_token': 'renewed_jwt_access',
              'refresh_token': 'renewed_jwt_refresh',
            }, 200);
          }
          if (options.headers['Authorization'] == 'Bearer renewed_jwt_access') {
            return _jsonBody([_sampleCdcResultJson(id: 25)], 200);
          }
          return _jsonBody({'detail': 'Token expired'}, 401);
        });

        final latest = await service.getLatestResult();
        expect(latest?.id, 25);
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> expires session and clears tokens
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Session revoked'}, 401),
        );

        await expectLater(
          () => service.scoreAnswers(_sampleCdcAnswers),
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

    test('Integrates cleanly with unchanged RiskProvider lifecycle', () async {
      final stored = <Map<String, dynamic>>[];

      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        if (options.method == 'GET' &&
            options.path == '/risk-assessment/history') {
          return _jsonBody(stored, 200);
        }
        if (options.method == 'POST' &&
            options.path == '/risk-assessment/cdc') {
          final body = options.data as Map<String, dynamic>;
          final isSave = body['save'] == true;
          final res = _sampleCdcResultJson(id: isSave ? 77 : null);
          if (isSave) stored.insert(0, res);
          return _jsonBody(res, 200);
        }
        return _jsonBody({'detail': 'Not found'}, 404);
      });

      final provider = RiskProvider(service);
      await provider.loadInitial(userBmi: 27.5);
      expect(provider.hasLoaded, isTrue);
      expect(provider.questions, hasLength(7));
      expect(provider.latestResult, isNull);
      expect(provider.answers['q7_bmi'], 'bmi_overweight');

      for (final entry in _sampleCdcAnswers.entries) {
        provider.selectOption(entry.key, entry.value);
      }

      expect(await provider.submit(), isTrue);
      expect(provider.draftResult?.score, 6);
      expect(provider.latestResult, isNull); // preview only (save: false)

      expect(await provider.saveResult(), isTrue);
      expect(provider.latestResult?.id, 77);
      expect(provider.latestResult?.riskLevel, RiskLevel.moderate);
    });
  });

  group('ServiceRegistry & MyApp RiskProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.risk as integrated alongside existing live modules',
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
            AppModule.glucose,
            AppModule.water,
            AppModule.exercise,
            AppModule.meal,
            AppModule.risk,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiRiskService while USE_MOCKS and USE_MOCK_RISK fall back to MockRiskService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.risk), isTrue);
        expect(liveRegistry.riskService(), isA<ApiRiskService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.risk), isFalse);
        expect(globalMockRegistry.riskService(), isA<MockRiskService>());

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.risk,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.risk), isFalse);
        expect(moduleMockRegistry.riskService(), isA<MockRiskService>());
        expect(moduleMockRegistry.authService(), isA<AuthService>());
        expect(
          moduleMockRegistry.passwordResetService(),
          isA<ApiPasswordResetService>(),
        );
        expect(moduleMockRegistry.glucoseService(), isA<ApiGlucoseService>());
        expect(moduleMockRegistry.waterService(), isA<ApiWaterService>());
        expect(moduleMockRegistry.exerciseService(), isA<ApiExerciseService>());
        expect(moduleMockRegistry.mealService(), isA<ApiMealService>());
      },
    );

    testWidgets('MyApp exposes injected registry-backed RiskProvider',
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
      final injectedRiskProvider = RiskProvider(liveRegistry.riskService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          riskProvider: injectedRiskProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<RiskProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedRiskProvider));
    });
  });
}
