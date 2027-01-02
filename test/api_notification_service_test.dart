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
import 'package:aims_diabetes/models/notification_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/notification_provider.dart';
import 'package:aims_diabetes/services/api_exercise_service.dart';
import 'package:aims_diabetes/services/api_glucose_service.dart';
import 'package:aims_diabetes/services/api_meal_service.dart';
import 'package:aims_diabetes/services/api_notification_service.dart';
import 'package:aims_diabetes/services/api_water_service.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_notification_service.dart';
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

/// Minimal fake [HttpClientAdapter] to exercise [ApiNotificationService]
/// through the real [ApiClient] + [Dio] request/auth/error pipeline.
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
  group('ApiNotificationService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiNotificationService service;

    setUp(() async {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      await tokenStorage.save(
        access: 'valid_jwt_access',
        refresh: 'valid_jwt_refresh',
      );
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiNotificationService(apiClient);
    });

    test(
      'fetchNotificationsPage & getNotifications parse { items, unread_count }, map backend fields, and sort newest-first',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'items': [
              {
                'id': 11,
                'type': 'achievement',
                'title': 'Hydration goal reached',
                'body': null,
                'read': true,
                'created_at': '2026-11-30T08:00:00Z',
              },
              {
                'id': 12,
                'type': 'alert',
                'title': 'High glucose reading',
                'body': 'Post-meal reading was 210 mg/dL.',
                'read': false,
                'created_at': '2026-11-30T14:30:00',
              },
              {
                'id': 13,
                'type': 'water',
                'title': 'Hydration reminder',
                'body': 'Log a glass of water.',
                'read': false,
                'created_at': '2026-11-30T12:15:00Z',
              },
            ],
            'unread_count': 2,
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final page = await service.fetchNotificationsPage(
          unreadOnly: true,
          limit: 25,
        );

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'GET');
        expect(req.path, '/notifications');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
        expect(req.queryParameters['unread_only'], true);
        expect(req.queryParameters['limit'], 25);

        expect(page.unreadCount, 2);
        expect(service.lastUnreadCount, 2);
        expect(page.items, hasLength(3));

        // Sorted newest-first: 12 (14:30) -> 13 (12:15) -> 11 (08:00)
        expect(page.items[0].id, 12);
        expect(page.items[0].category, NotificationCategory.insight);
        expect(page.items[0].title, 'High glucose reading');
        expect(page.items[0].body, 'Post-meal reading was 210 mg/dL.');
        expect(page.items[0].isRead, isFalse);
        expect(page.items[0].createdAt.isUtc, isFalse);
        expect(
          page.items[0].createdAt.toUtc(),
          DateTime.utc(2026, 11, 30, 14, 30, 0),
        );

        expect(page.items[1].id, 13);
        expect(page.items[1].category, NotificationCategory.water);
        expect(page.items[1].isRead, isFalse);

        expect(page.items[2].id, 11);
        expect(page.items[2].category, NotificationCategory.insight);
        expect(page.items[2].body, '');
        expect(page.items[2].isRead, isTrue);

        // Default getNotifications() call uses unread_only=false & limit=100
        final list = await service.getNotifications();
        expect(list, hasLength(3));
        final defaultReq = adapter.requests.last;
        expect(defaultReq.queryParameters['unread_only'], false);
        expect(defaultReq.queryParameters['limit'], 100);
      },
    );

    test(
      'getNotifications rejects bare list response (expects object { items, unread_count })',
      () async {
        final adapter = _StubHttpClientAdapter((options) => _jsonBody([], 200));
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          service.getNotifications(),
          throwsA(isA<ApiException>()),
        );
      },
    );

    test(
      'markRead sends POST /notifications/{id}/read with Bearer and maps returned NotificationItem',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'id': 42,
            'type': 'info',
            'title': 'Weekly summary ready',
            'body': 'Tap to review your 7-day trends.',
            'read': true,
            'created_at': '2026-11-30T10:00:00Z',
          }, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final updated = await service.markRead(42);

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/notifications/42/read');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        expect(updated.id, 42);
        expect(updated.isRead, isTrue);
        expect(updated.title, 'Weekly summary ready');
      },
    );

    test(
      'markAllRead sends POST /notifications/mark-all-read with Bearer and returns updated count',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'updated': 4}, 200);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final updatedCount = await service.markAllRead();

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'POST');
        expect(req.path, '/notifications/mark-all-read');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');

        expect(updatedCount, 4);
        expect(service.lastUnreadCount, 0);
      },
    );

    test(
      'deleteNotification sends DELETE /notifications/{id} with Bearer and handles 204',
      () async {
        final adapter = _StubHttpClientAdapter((options) => _emptyBody(204));
        apiClient.rawDio.httpClientAdapter = adapter;

        await service.deleteNotification(99);

        expect(adapter.requests, hasLength(1));
        final req = adapter.requests.single;
        expect(req.method, 'DELETE');
        expect(req.path, '/notifications/99');
        expect(req.headers['Authorization'], 'Bearer valid_jwt_access');
      },
    );

    test(
      '429 Too Many Requests throws ApiException without clearing tokens or logging out',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Too many requests'}, 429);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          service.getNotifications(),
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
        // 1. 401 -> refresh 200 -> retried GET succeeds
        final refreshSuccessAdapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({
              'access_token': 'renewed_jwt_access',
              'refresh_token': 'renewed_jwt_refresh',
            }, 200);
          }
          if (options.headers['Authorization'] == 'Bearer renewed_jwt_access') {
            return _jsonBody({
              'items': [
                {
                  'id': 1,
                  'type': 'info',
                  'title': 'Synced',
                  'body': 'Back online',
                  'read': false,
                  'created_at': '2026-11-30T10:00:00Z',
                },
              ],
              'unread_count': 1,
            }, 200);
          }
          return _jsonBody({'detail': 'Token expired'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = refreshSuccessAdapter;

        final items = await service.getNotifications();
        expect(items, hasLength(1));
        expect(items.single.title, 'Synced');
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_jwt_access');

        // 2. 401 -> refresh 401 -> expires session and clears tokens
        apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
          (options) => _jsonBody({'detail': 'Session revoked'}, 401),
        );

        await expectLater(
          () => service.markAllRead(),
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

    test(
      'Integrates cleanly with unchanged NotificationProvider lifecycle',
      () async {
        final stored = <Map<String, dynamic>>[
          {
            'id': 1,
            'type': 'water',
            'title': 'Hydration reminder',
            'body': 'Drink a glass of water.',
            'read': false,
            'created_at': '2026-11-30T12:00:00Z',
          },
          {
            'id': 2,
            'type': 'achievement',
            'title': 'Goal met',
            'body': '7-day streak!',
            'read': false,
            'created_at': '2026-11-30T10:00:00Z',
          },
        ];

        final adapter = _StubHttpClientAdapter((options) {
          if (options.method == 'GET' && options.path == '/notifications') {
            final unread = stored.where((e) => e['read'] == false).length;
            return _jsonBody({'items': stored, 'unread_count': unread}, 200);
          }
          if (options.method == 'POST' &&
              options.path == '/notifications/1/read') {
            final item = stored.firstWhere((e) => e['id'] == 1);
            item['read'] = true;
            return _jsonBody(item, 200);
          }
          if (options.method == 'POST' &&
              options.path == '/notifications/mark-all-read') {
            var updated = 0;
            for (final item in stored) {
              if (item['read'] == false) {
                item['read'] = true;
                updated++;
              }
            }
            return _jsonBody({'updated': updated}, 200);
          }
          if (options.method == 'DELETE' &&
              options.path == '/notifications/2') {
            stored.removeWhere((e) => e['id'] == 2);
            return _emptyBody(204);
          }
          return _jsonBody({'detail': 'Not found'}, 404);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final provider = NotificationProvider(
          service,
          () => DateTime(2026, 11, 30, 15, 0),
        );

        await provider.loadInitial();
        expect(provider.hasLoaded, isTrue);
        expect(provider.items, hasLength(2));
        expect(provider.unreadCount, 2);

        expect(await provider.markRead(1), isTrue);
        expect(provider.unreadCount, 1);
        expect(provider.items.firstWhere((i) => i.id == 1).isRead, isTrue);

        expect(await provider.markAllRead(), isTrue);
        expect(provider.unreadCount, 0);

        expect(await provider.deleteNotification(2), isTrue);
        expect(provider.items, hasLength(1));
        expect(provider.items.single.id, 1);
      },
    );
  });

  group('ServiceRegistry & MyApp NotificationProvider wiring', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test(
      'ServiceRegistry marks AppModule.notification as integrated alongside existing live modules',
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
            AppModule.notification,
          ]),
        );
      },
    );

    test(
      'Live configuration selects ApiNotificationService while USE_MOCKS and USE_MOCK_NOTIFICATION fall back to MockNotificationService',
      () {
        final liveRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(liveRegistry.useReal(AppModule.notification), isTrue);
        expect(
          liveRegistry.notificationService(),
          isA<ApiNotificationService>(),
        );

        final globalMockRegistry = ServiceRegistry.forTesting(
          useMocks: true,
          useMockFor: (_) => false,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(globalMockRegistry.useReal(AppModule.notification), isFalse);
        expect(
          globalMockRegistry.notificationService(),
          isA<MockNotificationService>(),
        );

        final moduleMockRegistry = ServiceRegistry.forTesting(
          useMocks: false,
          useMockFor: (module) => module == AppModule.notification,
          tokenStorage: tokenStorage,
          apiClient: apiClient,
          profileCache: ProfileCache(storage: fakeSecureStorage),
        );
        expect(moduleMockRegistry.useReal(AppModule.notification), isFalse);
        expect(
          moduleMockRegistry.notificationService(),
          isA<MockNotificationService>(),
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
      },
    );

    testWidgets('MyApp exposes injected registry-backed NotificationProvider',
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
      final injectedNotificationProvider = NotificationProvider(
        liveRegistry.notificationService(),
      );

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          notificationProvider: injectedNotificationProvider,
        ),
      );
      await tester.pumpAndSettle();

      final resolved = Provider.of<NotificationProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolved, same(injectedNotificationProvider));
    });
  });
}
