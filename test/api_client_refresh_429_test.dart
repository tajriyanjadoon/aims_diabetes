import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:aims_diabetes/core/network/api_client.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/network/token_storage.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/services/auth_service.dart';

class _FakeSecureStorage extends FlutterSecureStorage {
  _FakeSecureStorage() : super();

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
  const friendly429 = 'Too many attempts. Please wait a moment and try again.';

  group('ApiClient transient vs terminal refresh failures', () {
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;

    setUp(() {
      tokenStorage = TokenStorage(storage: _FakeSecureStorage());
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
    });

    test(
      '429 on POST /auth/refresh preserves tokens, does not expire session, and allows later retry',
      () async {
        await tokenStorage.save(
          access: 'expired_access',
          refresh: 'valid_refresh',
        );

        var rateLimited = true;
        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            if (rateLimited) {
              return _jsonBody(
                {'error': 'Rate limit exceeded: 20 per 1 minute'},
                429,
              );
            }
            return _jsonBody({
              'access_token': 'renewed_access',
              'refresh_token': 'renewed_refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
            }, 200);
          }

          final authHeader = options.headers['Authorization'] as String?;
          if (authHeader == 'Bearer renewed_access') {
            return _jsonBody({'id': 7, 'name': 'Sara'}, 200);
          }
          return _jsonBody({'detail': 'Token has expired.'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        // First call hits 401 -> refresh 429: fails softly without logging out.
        await expectLater(
          () => apiClient.get('/users/me'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 429)
                .having((e) => e.isRateLimited, 'isRateLimited', isTrue)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse)
                .having((e) => e.message, 'message', friendly429),
          ),
        );

        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'expired_access');
        expect(await tokenStorage.readRefresh(), 'valid_refresh');
        expect(
          adapter.requests.where((r) => r.path == '/auth/refresh'),
          hasLength(1),
        );
        expect(
          adapter.requests.where((r) => r.path == '/users/me'),
          hasLength(1),
        );

        // Once the rate limit clears, retrying the request refreshes and succeeds.
        rateLimited = false;
        final user = await apiClient.get('/users/me');
        expect(user, {'id': 7, 'name': 'Sara'});
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'renewed_access');
        expect(await tokenStorage.readRefresh(), 'renewed_refresh');
      },
    );

    test(
      'connectionTimeout on POST /auth/refresh preserves tokens and does not expire session',
      () async {
        await tokenStorage.save(
          access: 'expired_access',
          refresh: 'valid_refresh',
        );

        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            throw DioException.connectionTimeout(
              timeout: const Duration(seconds: 10),
              requestOptions: options,
            );
          }
          return _jsonBody({'detail': 'Token has expired.'}, 401);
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

        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'expired_access');
        expect(await tokenStorage.readRefresh(), 'valid_refresh');
      },
    );

    test(
      'connectionError on POST /auth/refresh preserves tokens and does not expire session',
      () async {
        await tokenStorage.save(
          access: 'expired_access',
          refresh: 'valid_refresh',
        );

        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            throw DioException.connectionError(
              requestOptions: options,
              reason: 'Failed host lookup',
            );
          }
          return _jsonBody({'detail': 'Token has expired.'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => apiClient.get('/users/me'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', isNull)
                .having((e) => e.isOffline, 'isOffline', isTrue)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isFalse)
                .having(
                  (e) => e.message,
                  'message',
                  contains('Cannot reach the server'),
                ),
          ),
        );

        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'expired_access');
        expect(await tokenStorage.readRefresh(), 'valid_refresh');
      },
    );

    test(
      'regression: 401 on POST /auth/refresh clears tokens and fires onSessionExpired',
      () async {
        await tokenStorage.save(
          access: 'expired_access',
          refresh: 'revoked_refresh',
        );

        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({'detail': 'Session revoked'}, 401);
          }
          return _jsonBody({'detail': 'Unauthorized'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => apiClient.get('/users/me'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 401)
                .having((e) => e.isUnauthorized, 'isUnauthorized', isTrue),
          ),
        );

        expect(
          adapter.requests.where((r) => r.path == '/auth/refresh'),
          hasLength(1),
        );
        expect(sessionExpiredCalls, 1);
        expect(await tokenStorage.readAccess(), isNull);
        expect(await tokenStorage.readRefresh(), isNull);
      },
    );

    test(
      'regression: happy path 401 -> refresh 200 -> retry with new Bearer -> 200 and __retried__ guard prevents second refresh',
      () async {
        await tokenStorage.save(
          access: 'expired_access',
          refresh: 'valid_refresh',
        );

        final sentAuthHeaders = <String?>[];
        var failRetryWith401 = false;

        final adapter = _StubHttpClientAdapter((options) {
          if (options.path == '/auth/refresh') {
            return _jsonBody({
              'access_token': 'new_access',
              'refresh_token': 'new_refresh',
              'token_type': 'bearer',
              'expires_in': 3600,
            }, 200);
          }

          sentAuthHeaders.add(options.headers['Authorization'] as String?);
          if (!failRetryWith401 &&
              options.headers['Authorization'] == 'Bearer new_access') {
            return _jsonBody({'id': 7, 'name': 'Sara'}, 200);
          }
          return _jsonBody({'detail': 'Token has expired.'}, 401);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        // 1. Happy path
        final data = await apiClient.get('/users/me');
        expect(data, {'id': 7, 'name': 'Sara'});
        expect(sentAuthHeaders, ['Bearer expired_access', 'Bearer new_access']);
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'new_access');
        expect(await tokenStorage.readRefresh(), 'new_refresh');

        // 2. Single-retry (__retried__) guard when retry also returns 401
        adapter.requests.clear();
        failRetryWith401 = true;

        await expectLater(
          () => apiClient.get('/users/me'),
          throwsA(
            isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401),
          ),
        );

        expect(
          adapter.requests.where((r) => r.path == '/auth/refresh'),
          hasLength(1),
        );
        final protectedCalls =
            adapter.requests.where((r) => r.path == '/users/me').toList();
        expect(protectedCalls, hasLength(2));
        expect(protectedCalls.last.extra['__retried__'], isTrue);
        expect(sessionExpiredCalls, 1);
        expect(await tokenStorage.readAccess(), isNull);
        expect(await tokenStorage.readRefresh(), isNull);
      },
    );

    test(
      '429 on login and change-password surfaces friendly rate-limit message in AuthProvider without expiring session',
      () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody(
            {'error': 'Rate limit exceeded: 5 per 1 minute'},
            429,
          );
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        final authService = AuthService(apiClient, tokenStorage);
        final authProvider = AuthProvider(authService);

        // Login 429
        final loginOk = await authProvider.login(
          email: 'user@example.com',
          password: 'Password1!',
        );
        expect(loginOk, isFalse);
        expect(authProvider.errorMessage, friendly429);
        expect(sessionExpiredCalls, 0);

        // Change-password 429 (with an active stored session)
        await tokenStorage.save(
          access: 'active_access',
          refresh: 'active_refresh',
        );
        final changeOk = await authProvider.changePassword(
          currentPassword: 'OldPassword1!',
          newPassword: 'NewPassword1!',
        );
        expect(changeOk, isFalse);
        expect(authProvider.errorMessage, friendly429);
        expect(sessionExpiredCalls, 0);
        expect(await tokenStorage.readAccess(), 'active_access');
        expect(await tokenStorage.readRefresh(), 'active_refresh');
      },
    );
  });
}
