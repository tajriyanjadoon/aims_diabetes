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
import 'package:aims_diabetes/models/meal_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/meal_provider.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_meal_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_meal_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiMealService] through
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
  group('ApiMealService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiMealService service;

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
      service = ApiMealService(
        apiClient,
        clock: () => fixedNow,
      );
    });

    test(
      'getTodayMeals sends GET /health-logs/meals?date=YYYY-MM-DD with Bearer + tz_offset, maps fields, and sorts chronologically',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          // Backend returns newest-first.
          return _jsonBody([
            {
              'id': 202,
              'user_id': 7,
              'meal_type': 'Lunch',
              'name': 'Grilled chicken salad',
              'description': 'Extra olive oil',
              'carbs_grams': 38.4,
              'calories': 410,
              'protein_g': 36,
              'fat_g': 18,
              'logged_at': '2026-11-30T13:15:00Z',
            },
            {
              'id': 201,
              'user_id': 7,
              'meal_type': 'Breakfast',
              'name': null,
              'description': 'Oatmeal, berries & nuts',
              'carbs_grams': 45,
              'calories': 320,
              'protein_g': null,
              'fat_g': null,
              'logged_at': '2026-11-30T08:30:00',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final meals = await service.getTodayMeals();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/meals');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['date'], '2026-11-30');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('days'), isFalse);

        expect(meals, hasLength(2));

        // Sorted chronologically (Breakfast -> Lunch)
        expect(meals[0].id, 201);
        expect(meals[0].userId, '7');
        expect(meals[0].mealType, 'Breakfast');
        expect(meals[0].foodName, 'Oatmeal, berries & nuts');
        expect(meals[0].carbsG, 45);
        expect(meals[0].calories, 320);
        expect(meals[0].proteinG, isNull);
        expect(meals[0].fatG, isNull);
        expect(meals[0].notes, isNull);
        expect(meals[0].loggedAt.isUtc, isFalse);
        expect(
          meals[0].loggedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 8, 30, 0),
        );

        expect(meals[1].id, 202);
        expect(meals[1].mealType, 'Lunch');
        expect(meals[1].foodName, 'Grilled chicken salad');
        expect(meals[1].carbsG, 38);
        expect(meals[1].calories, 410);
        expect(meals[1].proteinG, 36);
        expect(meals[1].fatG, 18);
        expect(meals[1].notes, 'Extra olive oil');
        expect(
          meals[1].loggedAt.toUtc(),
          DateTime.utc(2026, 11, 30, 13, 15, 0),
        );
      },
    );

    test(
      'getRecentMeals sends GET /health-logs/meals?days=7 with Bearer + tz_offset and returns newest-first',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody([
            {
              'id': 301,
              'user_id': 7,
              'meal_type': 'Dinner',
              'name': 'Salmon bowl',
              'description': 'Salmon bowl',
              'carbs_grams': 34,
              'calories': 520,
              'logged_at': '2026-11-29T19:00:00Z',
            },
            {
              'id': 302,
              'user_id': 7,
              'meal_type': 'Snack',
              'name': 'Apple & almonds',
              'description': 'Apple & almonds',
              'carbs_grams': 22,
              'calories': 190,
              'logged_at': '2026-11-30T15:30:00Z',
            },
          ], 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final meals = await service.getRecentMeals();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/meals');
        expect(req.queryParameters['days'], 7);
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);
        expect(req.queryParameters.containsKey('date'), isFalse);

        expect(meals, hasLength(2));
        expect(meals[0].id, 302); // newest first
        expect(meals[1].id, 301);
        expect(meals[0].notes, isNull); // description identical to name -> null
      },
    );

    test(
      'addMeal sends POST /health-logs/meals with 1:1 meal_type, carbs_grams, optional macros, and UTC logged_at',
      () async {
        final localTime = DateTime(2026, 11, 30, 12, 45);
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'id': 505,
            'user_id': 7,
            'meal_type': 'Dinner',
            'name': 'Baked salmon & quinoa',
            'description': 'Post-workout meal',
            'carbs_grams': 34,
            'calories': 480,
            'protein_g': 42,
            'fat_g': 16,
            'logged_at': localTime.toUtc().toIso8601String(),
          }, 201);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final created = await service.addMeal(
          mealType: 'Dinner',
          foodName: '  Baked salmon & quinoa  ',
          carbsG: 34,
          calories: 480,
          proteinG: 42,
          fatG: 16,
          loggedAt: localTime,
          notes: '  Post-workout meal  ',
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/health-logs/meals');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        final body = req.data as Map<String, dynamic>;
        expect(body['meal_type'], 'Dinner');
        expect(body['name'], 'Baked salmon & quinoa');
        expect(body['description'], 'Post-workout meal');
        expect(body['carbs_grams'], 34);
        expect(body['calories'], 480);
        expect(body['protein_g'], 42);
        expect(body['fat_g'], 16);
        expect(body['logged_at'], localTime.toUtc().toIso8601String());

        expect(created.id, 505);
        expect(created.mealType, 'Dinner');
        expect(created.foodName, 'Baked salmon & quinoa');
        expect(created.carbsG, 34);
        expect(created.calories, 480);
        expect(created.proteinG, 42);
        expect(created.fatG, 16);
        expect(created.notes, 'Post-workout meal');
        expect(created.loggedAt.toUtc(), localTime.toUtc());
      },
    );

    test(
      'addMeal omits optional protein_g, fat_g, and logged_at when null and defaults description to foodName',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'id': 506,
            'user_id': 7,
            'meal_type': 'Snack',
            'name': 'Greek yogurt',
            'description': 'Greek yogurt',
            'carbs_grams': 18,
            'calories': 150,
            'logged_at': '2026-11-30T16:00:00Z',
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final created = await service.addMeal(
          mealType: 'Snack',
          foodName: 'Greek yogurt',
          carbsG: 18,
          calories: 150,
        );

        final body = adapter.requests.single.data as Map<String, dynamic>;
        expect(body['meal_type'], 'Snack');
        expect(body['name'], 'Greek yogurt');
        expect(body['description'], 'Greek yogurt');
        expect(body['carbs_grams'], 18);
        expect(body['calories'], 150);
        expect(body.containsKey('protein_g'), isFalse);
        expect(body.containsKey('fat_g'), isFalse);
        expect(body.containsKey('logged_at'), isFalse);
        expect(created.proteinG, isNull);
        expect(created.fatG, isNull);
        expect(created.notes, isNull);
      },
    );

    test(
      'deleteMeal sends DELETE /health-logs/meals/{id} with Bearer and handles 204',
      () async {
        final adapter = _StubHttpClientAdapter((options) => _emptyBody(204));
        apiClient.rawDio.httpClientAdapter = adapter;

        await service.deleteMeal(88);

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'DELETE');
        expect(req.path, '/health-logs/meals/88');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
      },
    );

    test(
      'getDailySummary sends GET /health-logs/meals/daily-totals?date= and maps backend totals + non-hardcoded goals + by_meal_type',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'totals': {
              'calories': 1340,
              'carbs_g': 142.6,
              'protein_g': 88,
              'fat_g': 46,
              'meal_count': 3,
            },
            'goals': {
              'calories': 2200,
              'carbs_g': 220,
              'protein_g': 110,
              'fat_g': 75,
            },
            'by_meal_type': {
              'Breakfast': {
                'calories': 420,
                'carbs_g': 52,
                'protein_g': 20,
                'fat_g': 14,
                'meal_count': 1,
              },
              'Lunch': {
                'calories': 620,
                'carbs_g': 60,
                'protein_g': 48,
                'fat_g': 20,
                'meal_count': 1,
              },
              'Snack': {
                'calories': 300,
                'carbs_g': 31,
                'protein_g': 20,
                'fat_g': 12,
                'meal_count': 1,
              },
            },
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getDailySummary();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/health-logs/meals/daily-totals');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['date'], '2026-11-30');
        expect(req.queryParameters.containsKey('tz_offset'), isTrue);

        expect(summary.totalCalories, 1340);
        expect(summary.totalCarbsG, 143);
        expect(summary.totalProteinG, 88);
        expect(summary.totalFatG, 46);
        expect(summary.mealsCount, 3);
        // Uses backend goals (220/110/75), NOT hardcoded 180/90/60.
        expect(summary.carbsGoalG, 220);
        expect(summary.proteinGoalG, 110);
        expect(summary.fatGoalG, 75);
        expect(summary.carbsProgress, closeTo(143 / 220, 0.0001));
      },
    );

    test(
      'getDailySummary handles null/missing macros and falls back to summing by_meal_type if totals is omitted',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'date': '2026-11-30',
            'totals': null,
            'goals': {'carbs_g': 160},
            'by_meal_type': {
              'Breakfast': {
                'calories': 300,
                'carbs_g': 40,
                'protein_g': null,
                'fat_g': null,
                'meal_count': 1,
              },
              'Dinner': {
                'calories': 500,
                'carbs_g': 50,
                'protein_g': 35,
                'fat_g': 15,
                'meal_count': 1,
              },
            },
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final summary = await service.getDailySummary();

        expect(summary.totalCalories, 800);
        expect(summary.totalCarbsG, 90);
        expect(summary.totalProteinG, 35);
        expect(summary.totalFatG, 15);
        expect(summary.mealsCount, 2);
        expect(summary.carbsGoalG, 160);
        expect(summary.proteinGoalG, MealDailySummary.defaultProteinGoalG);
        expect(summary.fatGoalG, MealDailySummary.defaultFatGoalG);
      },
    );

    test(
      '429 Too Many Requests throws ApiException without clearing tokens or logging out',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody(
            {'detail': 'Rate limit exceeded. Try again shortly.'},
            429,
          );
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          service.getTodayMeals(),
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
        // 1. 401 -> refresh 200 -> retried request succeeds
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
                'user_id': 7,
                'meal_type': 'Breakfast',
                'name': 'Oatmeal',
                'description': 'Oatmeal',
                'carbs_grams': 45,
                'calories': 320,
                'logged_at': '2026-11-30T08:00:00Z',
              },
            ], 200);
          }
          return _jsonBody({'detail': 'Token has expired.'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

        final meals = await service.getTodayMeals();
        expect(meals, hasLength(1));
        expect(meals.single.foodName, 'Oatmeal');
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> expires session and surfaces 401 ApiException
        final refreshRevokedAdapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Session revoked'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = refreshRevokedAdapter;

        await expectLater(
          () => service.getDailySummary(),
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

    test('Integrates cleanly with unchanged MealProvider lifecycle', () async {
      final stored = <Map<String, dynamic>>[];

      final adapter = _StubHttpClientAdapter((options) {
        if (options.method == 'POST' && options.path == '/health-logs/meals') {
          final body = options.data as Map<String, dynamic>;
          final created = <String, dynamic>{
            'id': 1,
            'user_id': 7,
            'meal_type': body['meal_type'],
            'name': body['name'],
            'description': body['description'],
            'carbs_grams': body['carbs_grams'],
            'calories': body['calories'],
            'protein_g': body['protein_g'],
            'fat_g': body['fat_g'],
            'logged_at': '2026-11-30T08:00:00Z',
          };
          stored.insert(0, created);
          return _jsonBody(created, 201);
        }
        if (options.method == 'DELETE' &&
            options.path == '/health-logs/meals/1') {
          stored.removeWhere((item) => item['id'] == 1);
          return _emptyBody(204);
        }
        if (options.path == '/health-logs/meals/daily-totals') {
          final calories = stored.fold<int>(
            0,
            (sum, item) => sum + ((item['calories'] as num?)?.round() ?? 0),
          );
          final carbs = stored.fold<int>(
            0,
            (sum, item) => sum + ((item['carbs_grams'] as num?)?.round() ?? 0),
          );
          return _jsonBody({
            'date': '2026-11-30',
            'totals': {
              'calories': calories,
              'carbs_g': carbs,
              'protein_g': 0,
              'fat_g': 0,
              'meal_count': stored.length,
            },
            'goals': {
              'carbs_g': 200,
              'protein_g': 100,
              'fat_g': 70,
            },
            'by_meal_type': const <String, dynamic>{},
          }, 200);
        }
        return _jsonBody(stored, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = MealProvider(service);
      await provider.loadToday();
      expect(provider.hasLoaded, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.summary.carbsGoalG, 200);

      final added = await provider.addMeal(
        mealType: 'Breakfast',
        foodName: 'Oatmeal',
        carbsG: 45,
        calories: 320,
      );
      expect(added, isTrue);
      expect(provider.todayMeals, hasLength(1));
      expect(provider.recentMeals, hasLength(1));
      expect(provider.totalCalories, 320);
      expect(provider.totalCarbsG, 45);
      expect(provider.mealsCount, 1);

      final deleted = await provider.deleteMeal(1);
      expect(deleted, isTrue);
      expect(provider.isEmpty, isTrue);
      expect(provider.totalCalories, 0);
      expect(provider.mealsCount, 0);
    });
  });

  group('ServiceRegistry & MyApp MealProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.meal as integrated alongside auth, passwordReset, glucose, water, and exercise',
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
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiMealService while USE_MOCKS and USE_MOCK_MEAL fall back to MockMealService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.meal), isTrue);
        expect(liveRegistry.mealService(), isA<ApiMealService>());

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.meal), isFalse);
        expect(globalMockRegistry.mealService(), isA<MockMealService>());

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.meal,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.meal), isFalse);
        expect(moduleMockRegistry.mealService(), isA<MockMealService>());
        expect(moduleMockRegistry.authService(), isA<AuthService>());
        expect(
          moduleMockRegistry.passwordResetService(),
          isA<ApiPasswordResetService>(),
        );
        expect(moduleMockRegistry.glucoseService(), isA<ApiGlucoseService>());
        expect(moduleMockRegistry.waterService(), isA<ApiWaterService>());
        expect(moduleMockRegistry.exerciseService(), isA<ApiExerciseService>());
      },
    );

    testWidgets('MyApp exposes injected registry-backed MealProvider',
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
      final injectedMealProvider = MealProvider(liveRegistry.mealService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          mealProvider: injectedMealProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<MealProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedMealProvider));
    });
  });
}
