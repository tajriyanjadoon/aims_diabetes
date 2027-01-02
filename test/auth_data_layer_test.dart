import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'package:aims_diabetes/core/network/api_client.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/network/token_storage.dart';
import 'package:aims_diabetes/core/utils/profile_enum_mapper.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/profile_cache.dart';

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

  group('AuthService profile hydration & enum slug mapping', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ProfileCache profileCache;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late AuthService authService;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      profileCache = ProfileCache(storage: fakeSecureStorage);
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      authService = AuthService(
        apiClient,
        tokenStorage,
        profileCache: profileCache,
      );
    });

    test('getCurrentUser calls GET /users/me with Bearer token and parses UserModel', () async {
      await tokenStorage.save(access: 'stored_access', refresh: 'stored_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({
          'id': 7,
          'name': 'Sara Ahmed',
          'email': 'sara@example.com',
          'age': 32,
          'gender': 'female',
          'height_cm': 165.0,
          'weight_kg': 68.0,
          'diabetes_type': 'type1',
          'bmi': 25.0,
          'bmi_category': 'Overweight',
          'created_at': '2026-10-22T20:15:00',
        }, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = AuthProvider(authService);
      await provider.initialize();

      expect(adapter.requests, hasLength(1));
      expect(adapter.requests.single.method, 'GET');
      expect(adapter.requests.single.path, '/users/me');
      expect(
        adapter.requests.single.headers['Authorization'],
        'Bearer stored_access',
      );
      expect(provider.isAuthenticated, isTrue);
      expect(provider.currentUser?.name, 'Sara Ahmed');
      expect(provider.currentUser?.gender, 'female');
      expect(provider.currentUser?.diabetesType, 'type1');
    });

    test('initialize() clears TokenStorage on 401 from GET /users/me + refresh, but preserves tokens on network timeout', () async {
      // 1. Network timeout preserves stored tokens and does not log out.
      await tokenStorage.save(access: 'stored_access', refresh: 'stored_refresh');
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        );
      });

      final offlineProvider = AuthProvider(authService);
      await offlineProvider.initialize();

      expect(offlineProvider.isAuthenticated, isTrue);
      expect(offlineProvider.currentUser, isNull);
      expect(offlineProvider.errorMessage, contains('timed out'));
      expect(await tokenStorage.readAccess(), 'stored_access');
      expect(await tokenStorage.readRefresh(), 'stored_refresh');
      expect(sessionExpiredCalls, 0);

      // 2. Terminal 401 clears stored tokens and leaves user unauthenticated.
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        return _jsonBody({'detail': 'Token revoked'}, 401);
      });

      final revokedProvider = AuthProvider(authService);
      await revokedProvider.initialize();

      expect(revokedProvider.isAuthenticated, isFalse);
      expect(revokedProvider.currentUser, isNull);
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
    });

    test('updateProfile converts UI display labels to backend slugs on PUT /users/me', () async {
      await tokenStorage.save(access: 'stored_access', refresh: 'stored_refresh');
      final adapter = _StubHttpClientAdapter((options) {
        final body = options.data as Map<String, dynamic>;
        return _jsonBody({
          'id': 7,
          'name': body['name'] ?? 'Sara Ahmed',
          'email': body['email'] ?? 'sara@example.com',
          'gender': body['gender'],
          'diabetes_type': body['diabetes_type'],
          'created_at': '2026-10-22T20:15:00',
        }, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final updated = await authService.updateProfile(
        name: 'Sara Ahmed',
        email: 'sara@example.com',
        gender: 'Female',
        diabetesType: 'Type 1',
      );

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'PUT');
      expect(req.path, '/users/me');
      final body = req.data as Map<String, dynamic>;
      expect(body['gender'], 'female');
      expect(body['diabetes_type'], 'type1');
      expect(updated.gender, 'female');
      expect(updated.diabetesType, 'type1');

      // Unknown or null values are safely omitted from the PUT payload.
      adapter.requests.clear();
      await authService.updateProfile(
        name: 'Sara Ahmed',
        gender: 'unexpected-value',
        diabetesType: null,
      );
      final unknownBody = adapter.requests.single.data as Map<String, dynamic>;
      expect(unknownBody.containsKey('gender'), isFalse);
      expect(unknownBody.containsKey('diabetes_type'), isFalse);
    });

    test('ProfileEnumMapper maps all gender and diabetes_type pairs bidirectionally and handles null/unknown safely', () {
      const genderPairs = <String, String>{
        'Male': 'male',
        'Female': 'female',
        'Other': 'other',
      };
      for (final entry in genderPairs.entries) {
        expect(ProfileEnumMapper.genderToApi(entry.key), entry.value);
        expect(ProfileEnumMapper.genderToDisplay(entry.value), entry.key);
        expect(ProfileEnumMapper.genderToDisplay(entry.key), entry.key);
      }

      const diabetesPairs = <String, String>{
        'Type 1': 'type1',
        'Type 2': 'type2',
        'Gestational': 'gestational',
        'Prediabetes': 'prediabetes',
        'None': 'none',
        'Other': 'other',
      };
      for (final entry in diabetesPairs.entries) {
        expect(ProfileEnumMapper.diabetesTypeToApi(entry.key), entry.value);
        expect(ProfileEnumMapper.diabetesTypeToDisplay(entry.value), entry.key);
        expect(ProfileEnumMapper.diabetesTypeToDisplay(entry.key), entry.key);
      }

      expect(ProfileEnumMapper.genderToApi(null), isNull);
      expect(ProfileEnumMapper.genderToApi('  '), isNull);
      expect(ProfileEnumMapper.genderToApi('alien'), isNull);
      expect(ProfileEnumMapper.genderToDisplay(null), isNull);
      expect(ProfileEnumMapper.genderToDisplay('  '), isNull);
      expect(ProfileEnumMapper.genderToDisplay('custom'), 'custom');

      expect(ProfileEnumMapper.diabetesTypeToApi(null), isNull);
      expect(ProfileEnumMapper.diabetesTypeToApi('unknown'), isNull);
      expect(ProfileEnumMapper.diabetesTypeToDisplay(null), isNull);
      expect(ProfileEnumMapper.diabetesTypeToDisplay('custom'), 'custom');
    });

    test('ProfileCache persists UserModel on login/getCurrentUser, keeps it on offline restart, updates on 200, and clears on logout/401', () async {
      // 1. Login writes cached_user to secure storage.
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        if (options.path == '/auth/login') {
          return _jsonBody({
            'access_token': 'acc_1',
            'refresh_token': 'ref_1',
            'token_type': 'bearer',
            'expires_in': 3600,
            'user': {
              'id': 7,
              'name': 'Sara Cached',
              'email': 'sara@example.com',
              'age': 31,
              'gender': 'female',
            },
          }, 200);
        }
        return _jsonBody({'detail': 'Not found'}, 404);
      });

      final loggedIn = await authService.login(
        email: 'sara@example.com',
        password: 'Password1!',
      );
      expect(loggedIn.name, 'Sara Cached');
      expect((await profileCache.read())?.name, 'Sara Cached');

      // 2. Restart offline (timeout): initialize() loads cached user and keeps it.
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        throw DioException.connectionTimeout(
          timeout: const Duration(seconds: 10),
          requestOptions: options,
        );
      });
      final offlineRestartProvider = AuthProvider(authService);
      await offlineRestartProvider.initialize();
      expect(offlineRestartProvider.isAuthenticated, isTrue);
      expect(offlineRestartProvider.currentUser?.name, 'Sara Cached');
      expect(offlineRestartProvider.errorMessage, contains('timed out'));

      // 3. Restart online (200): initialize() updates currentUser + re-caches.
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter((options) {
        return _jsonBody({
          'id': 7,
          'name': 'Sara Fresh',
          'email': 'sara@example.com',
          'age': 32,
          'gender': 'female',
        }, 200);
      });
      final onlineRestartProvider = AuthProvider(authService);
      await onlineRestartProvider.initialize();
      expect(onlineRestartProvider.isAuthenticated, isTrue);
      expect(onlineRestartProvider.currentUser?.name, 'Sara Fresh');
      expect((await profileCache.read())?.name, 'Sara Fresh');

      // 4. Logout clears cached_user alongside tokens.
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
        (options) => _jsonBody({'status': 'ok'}, 200),
      );
      await authService.logout();
      expect(await profileCache.read(), isNull);
      expect(await tokenStorage.readAccess(), isNull);

      // 5. 401 on restart clears cached_user + tokens and logs out.
      await tokenStorage.save(access: 'revoked_acc', refresh: 'revoked_ref');
      await profileCache.write(loggedIn);
      apiClient.rawDio.httpClientAdapter = _StubHttpClientAdapter(
        (options) => _jsonBody({'detail': 'Session revoked'}, 401),
      );
      final revokedRestartProvider = AuthProvider(authService);
      await revokedRestartProvider.initialize();
      expect(revokedRestartProvider.isAuthenticated, isFalse);
      expect(revokedRestartProvider.currentUser, isNull);
      expect(await profileCache.read(), isNull);
      expect(await tokenStorage.readAccess(), isNull);
    });
  });
}
