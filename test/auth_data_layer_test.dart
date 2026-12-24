import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:aims_diabetes/core/network/api_client.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/network/token_storage.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/services/auth_service.dart';

// In-memory fake secure storage for test isolation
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
  }) async => _data[key];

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

// Fake ApiClient that simulates backend responses without live networking
class FakeApiClient extends ApiClient {
  FakeApiClient(super.tokens, super.onSessionExpired);

  final List<String> requestedPaths = [];
  dynamic lastPostedData;
  dynamic postResponse;
  Exception? postError;

  @override
  Future<dynamic> post(
    String path, {
    dynamic data,
    Map<String, dynamic>? queryParameters,
    Options? options,
  }) async {
    requestedPaths.add(path);
    lastPostedData = data;
    if (postError != null) throw postError!;
    return postResponse;
  }
}

// Minimal fake HttpClientAdapter to test ApiClient's real Dio interceptors
// without live networking.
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

ResponseBody _jsonBody(Map<String, dynamic> body, int statusCode) {
  return ResponseBody.fromString(
    jsonEncode(body),
    statusCode,
    headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    },
  );
}

void main() {
  group('UserModel', () {
    test('Correctly deserializes full backend response JSON', () {
      final json = {
        'id': 7,
        'name': 'Sara Connor',
        'email': 'sara@example.com',
        'age': 34,
        'gender': 'Female',
        'height_cm': 165.0,
        'weight_kg': 62.5,
        'diabetes_type': 'Type 2',
        'photo_url': 'https://example.com/photo.jpg',
        'bmi': 22.96,
        'bmi_category': 'Normal',
        'created_at': '2026-10-22T20:15:00',
      };

      final user = UserModel.fromJson(json);

      expect(user.id, 7);
      expect(user.name, 'Sara Connor');
      expect(user.email, 'sara@example.com');
      expect(user.age, 34);
      expect(user.gender, 'Female');
      expect(user.heightCm, 165.0);
      expect(user.weightKg, 62.5);
      expect(user.diabetesType, 'Type 2');
      expect(user.bmi, 22.96);
      expect(user.bmiCategory, 'Normal');
      expect(user.createdAt, isNotNull);
    });

    test('Correctly deserializes new user registration payload with null profile fields', () {
      final json = {
        'id': 10,
        'name': 'John Doe',
        'email': 'john@example.com',
        'age': null,
        'gender': null,
        'height_cm': null,
        'weight_kg': null,
        'bmi': null,
        'created_at': '2026-11-26T10:00:00',
      };

      final user = UserModel.fromJson(json);

      expect(user.id, 10);
      expect(user.name, 'John Doe');
      expect(user.email, 'john@example.com');
      expect(user.age, isNull);
      expect(user.bmi, isNull);
      expect(user.heightCm, isNull);
    });

    test('toJson and copyWith work as expected', () {
      const user = UserModel(
        id: 1,
        name: 'Alice',
        email: 'alice@example.com',
        age: 28,
      );

      final map = user.toJson();
      expect(map['id'], 1);
      expect(map['name'], 'Alice');
      expect(map['age'], 28);
      expect(map.containsKey('height_cm'), isFalse);

      final updated = user.copyWith(name: 'Alice Smith', heightCm: 170.0);
      expect(updated.name, 'Alice Smith');
      expect(updated.heightCm, 170.0);
      expect(updated.email, 'alice@example.com');
    });
  });

  group('AuthService', () {
    late TokenStorage tokenStorage;
    late FakeApiClient apiClient;
    late AuthService authService;

    final sampleAuthResponse = {
      'access_token': 'jwt_access_12345',
      'refresh_token': 'jwt_refresh_67890',
      'token_type': 'bearer',
      'expires_in': 3600,
      'user': {
        'id': 5,
        'name': 'Bob Ross',
        'email': 'bob@example.com',
        'age': 45,
      },
    };

    setUp(() {
      tokenStorage = TokenStorage(storage: FakeSecureStorage());
      apiClient = FakeApiClient(tokenStorage, () {});
      authService = AuthService(apiClient, tokenStorage);
    });

    test('login persists tokens and returns UserModel', () async {
      apiClient.postResponse = sampleAuthResponse;

      final user = await authService.login(
        email: 'bob@example.com',
        password: 'password123',
      );

      expect(user.id, 5);
      expect(user.name, 'Bob Ross');
      expect(apiClient.requestedPaths, contains('/auth/login'));
      expect(apiClient.lastPostedData['email'], 'bob@example.com');
      expect(await tokenStorage.readAccess(), 'jwt_access_12345');
      expect(await tokenStorage.readRefresh(), 'jwt_refresh_67890');
      expect(await authService.hasSession(), isTrue);
    });

    test('register persists tokens and returns UserModel', () async {
      apiClient.postResponse = sampleAuthResponse;

      final user = await authService.register(
        name: 'Bob Ross',
        email: 'bob@example.com',
        password: 'password123',
      );

      expect(user.id, 5);
      expect(apiClient.requestedPaths, contains('/auth/register'));
      expect(apiClient.lastPostedData['name'], 'Bob Ross');
      expect(await tokenStorage.readAccess(), 'jwt_access_12345');
    });

    test('refreshToken updates stored credentials', () async {
      await tokenStorage.save(access: 'old_access', refresh: 'old_refresh');
      apiClient.postResponse = {
        'access_token': 'new_access_token',
        'refresh_token': 'new_refresh_token',
        'token_type': 'bearer',
      };

      await authService.refreshToken();

      expect(apiClient.requestedPaths, contains('/auth/refresh'));
      expect(await tokenStorage.readAccess(), 'new_access_token');
      expect(await tokenStorage.readRefresh(), 'new_refresh_token');
    });

    test('forgotPassword sends email payload', () async {
      apiClient.postResponse = {'message': 'Password reset request received'};

      await authService.forgotPassword('bob@example.com');

      expect(apiClient.requestedPaths, contains('/auth/forgot-password'));
      expect(apiClient.lastPostedData['email'], 'bob@example.com');
    });

    test('changePassword sends current and new password', () async {
      apiClient.postResponse = {'message': 'Password changed successfully'};

      await authService.changePassword(
        currentPassword: 'old_pass_123',
        newPassword: 'new_pass_456',
      );

      expect(apiClient.requestedPaths, contains('/auth/change-password'));
      expect(apiClient.lastPostedData['current_password'], 'old_pass_123');
      expect(apiClient.lastPostedData['new_password'], 'new_pass_456');
    });

    test('changePassword saves newly issued token pair when returned by backend', () async {
      await tokenStorage.save(access: 'old_access', refresh: 'old_refresh');
      apiClient.postResponse = {
        'message': 'Password changed successfully',
        'access_token': 'fresh_access_after_pw',
        'refresh_token': 'fresh_refresh_after_pw',
        'token_type': 'bearer',
        'expires_in': 3600,
      };

      await authService.changePassword(
        currentPassword: 'old_pass_123',
        newPassword: 'new_pass_456',
      );

      expect(apiClient.requestedPaths, contains('/auth/change-password'));
      expect(await tokenStorage.readAccess(), 'fresh_access_after_pw');
      expect(await tokenStorage.readRefresh(), 'fresh_refresh_after_pw');
    });

    test('logout calls POST /auth/logout before clearing stored credentials', () async {
      await tokenStorage.save(access: 'token_to_clear', refresh: 'refresh_to_clear');
      apiClient.postResponse = {'message': 'Logged out.'};
      expect(await authService.hasSession(), isTrue);

      await authService.logout();

      expect(apiClient.requestedPaths, contains('/auth/logout'));
      expect(await authService.hasSession(), isFalse);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('logout still clears local credentials when server logout fails', () async {
      await tokenStorage.save(access: 'token_to_clear', refresh: 'refresh_to_clear');
      apiClient.postError = ApiException('Offline', statusCode: 401);

      await authService.logout();

      expect(apiClient.requestedPaths, contains('/auth/logout'));
      expect(await authService.hasSession(), isFalse);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('Propagates ApiException on authentication failure', () async {
      apiClient.postError = ApiException('Incorrect email or password', statusCode: 401);

      expect(
        () => authService.login(email: 'bad@example.com', password: 'wrong'),
        throwsA(isA<ApiException>().having((e) => e.message, 'message', 'Incorrect email or password')),
      );
    });
  });

  group('ApiClient session revocation & retry guard', () {
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;

    setUp(() {
      tokenStorage = TokenStorage(storage: FakeSecureStorage());
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
    });

    test('401 with revoked refresh token attempts one refresh then expires session', () async {
      await tokenStorage.save(access: 'stale_access', refresh: 'revoked_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        if (options.path == '/auth/refresh') {
          return _jsonBody({'detail': 'Session revoked'}, 401);
        }
        return _jsonBody({'detail': 'Unauthorized'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => apiClient.get('/users/me'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      final refreshCalls = adapter.requests.where((r) => r.path == '/auth/refresh');
      expect(refreshCalls, hasLength(1));
      expect(sessionExpiredCalls, 1);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('401 on retried request after refresh stops without looping or stalling', () async {
      await tokenStorage.save(access: 'stale_access', refresh: 'valid_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        if (options.path == '/auth/refresh') {
          return _jsonBody({
            'access_token': 'renewed_access',
            'refresh_token': 'renewed_refresh',
          }, 200);
        }
        // Always 401 even after refresh (e.g. session revoked mid-flight).
        return _jsonBody({'detail': 'Revoked'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => apiClient.get('/users/me'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      final refreshCalls = adapter.requests.where((r) => r.path == '/auth/refresh');
      final protectedCalls = adapter.requests.where((r) => r.path == '/users/me').toList();
      expect(refreshCalls, hasLength(1));
      expect(protectedCalls, hasLength(2));
      expect(protectedCalls.last.extra['__retried__'], isTrue);
      expect(sessionExpiredCalls, 1);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('pre-marked __retried__ 401 skips refresh and expires session immediately', () async {
      await tokenStorage.save(access: 'stale_access', refresh: 'valid_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Unauthorized'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => apiClient.get(
          '/users/me',
          options: Options(extra: const {'__retried__': true}),
        ),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
      );

      final refreshCalls = adapter.requests.where((r) => r.path == '/auth/refresh');
      expect(refreshCalls, isEmpty);
      expect(sessionExpiredCalls, 1);
      expect(await tokenStorage.readAccess(), isNull);
    });

    test('401 on POST /auth/logout does not trigger refresh or onSessionExpired', () async {
      await tokenStorage.save(access: 'revoked_access', refresh: 'revoked_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Revoked'}, 401);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final service = AuthService(apiClient, tokenStorage);
      await service.logout();

      expect(adapter.requests.map((r) => r.path).toList(), ['/auth/logout']);
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('happy path: 401 -> refresh 200 -> retry via refreshDio with NEW Bearer -> 200', () async {
      await tokenStorage.save(access: 'expired_access', refresh: 'valid_refresh');

      // Snapshot the Authorization header at send time: the retry reuses (and
      // mutates) the same RequestOptions object, so reading adapter.requests
      // afterwards would show the new token on both calls.
      final sentAuthHeaders = <String, List<String?>>{};
      var protectedCalls = 0;
      final adapter = _StubHttpClientAdapter((options) {
        sentAuthHeaders
            .putIfAbsent(options.path, () => [])
            .add(options.headers['Authorization'] as String?);
        if (options.path == '/auth/refresh') {
          return _jsonBody({
            'access_token': 'new_access',
            'refresh_token': 'new_refresh',
            'token_type': 'bearer',
            'expires_in': 3600,
          }, 200);
        }
        protectedCalls++;
        return protectedCalls == 1
            ? _jsonBody({'detail': 'Token has expired.'}, 401)
            : _jsonBody({'id': 7, 'name': 'Sara'}, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      // Counts requests that pass through the main (intercepted) _dio. If the
      // retry went through _dio instead of refreshDio, this would be 2.
      var mainDioRequests = 0;
      apiClient.rawDio.interceptors.add(InterceptorsWrapper(
        onRequest: (options, handler) {
          mainDioRequests++;
          handler.next(options);
        },
      ));

      final data = await apiClient.get('/users/me');

      // Retried request succeeded with 200 and its body reached the caller.
      expect(data, {'id': 7, 'name': 'Sara'});

      // Exactly one refresh, carrying the stored refresh token, no Bearer needed.
      expect(adapter.requests.where((r) => r.path == '/auth/refresh'), hasLength(1));
      final refreshReq = adapter.requests.firstWhere((r) => r.path == '/auth/refresh');
      expect(refreshReq.data, {'refresh_token': 'valid_refresh'});

      // New tokens persisted.
      expect(await tokenStorage.readAccess(), 'new_access');
      expect(await tokenStorage.readRefresh(), 'new_refresh');

      // Original went out with the expired token; the retry with the NEW one.
      expect(sentAuthHeaders['/users/me'], ['Bearer expired_access', 'Bearer new_access']);
      expect(sentAuthHeaders['/users/me']!.last, isNot(contains('expired_access')));

      // Retry was marked and went through refreshDio (bypassing _dio's
      // interceptors), so the header above was attached explicitly by the
      // interceptor's retry code, not re-read from storage by onRequest.
      final usersMeCalls = adapter.requests.where((r) => r.path == '/users/me').toList();
      expect(usersMeCalls, hasLength(2));
      expect(usersMeCalls.last.extra['__retried__'], isTrue);
      expect(mainDioRequests, 1);

      // No session expiry on the happy path.
      expect(sessionExpiredCalls, 0);
    });

    test('connectionTimeout does not clear tokens or trigger onSessionExpired', () async {
      await tokenStorage.save(access: 'valid_access', refresh: 'valid_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        );
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => apiClient.get('/users/me'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', isNull)
              .having((e) => e.isOffline, 'isOffline', isTrue)
              .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse)
              .having((e) => e.message, 'message', contains('timed out')),
        ),
      );

      expect(adapter.requests.where((r) => r.path == '/auth/refresh'), isEmpty);
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'valid_access');
      expect(await tokenStorage.readRefresh(), 'valid_refresh');
    });

    test('connectionError does not clear tokens or trigger onSessionExpired', () async {
      await tokenStorage.save(access: 'valid_access', refresh: 'valid_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        throw DioException.connectionError(
          requestOptions: options,
          reason: 'Failed host lookup',
        );
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => apiClient.get('/users/me'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', isNull)
              .having((e) => e.isOffline, 'isOffline', isTrue)
              .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse)
              .having((e) => e.message, 'message', contains('Cannot reach the server')),
        ),
      );

      expect(adapter.requests.where((r) => r.path == '/auth/refresh'), isEmpty);
      expect(sessionExpiredCalls, 0);
      expect(await tokenStorage.readAccess(), 'valid_access');
      expect(await tokenStorage.readRefresh(), 'valid_refresh');
    });
  });
}
