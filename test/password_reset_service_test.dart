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
import 'package:aims_diabetes/providers/password_reset_provider.dart';
import 'package:aims_diabetes/screens/authentication/forgot_password_screen.dart';
import 'package:aims_diabetes/screens/authentication/login_screen.dart';
import 'package:aims_diabetes/screens/authentication/otp_verification_screen.dart';
import 'package:aims_diabetes/screens/authentication/password_reset_success_screen.dart';
import 'package:aims_diabetes/screens/authentication/reset_password_screen.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_password_reset_service.dart';
import 'package:aims_diabetes/services/password_reset_service.dart';
import 'package:aims_diabetes/services/profile_cache.dart';

/// In-memory fake secure storage for verifying TokenStorage isolation.
class FakeSecureStorage extends FlutterSecureStorage {
  FakeSecureStorage() : super();
  final Map<String, String> _data = {};

  Map<String, String> get snapshot => Map<String, String>.unmodifiable(_data);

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

/// Minimal fake [HttpClientAdapter] to exercise [ApiPasswordResetService]
/// through the real [ApiClient] + [Dio] request/error pipeline without network.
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

void main() {
  group('ApiPasswordResetService', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late int sessionExpiredCalls;
    late ApiClient apiClient;
    late ApiPasswordResetService service;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      sessionExpiredCalls = 0;
      apiClient = ApiClient(tokenStorage, () => sessionExpiredCalls++);
      service = ApiPasswordResetService(apiClient);
    });

    test('developmentOtpHint is null so no dev banner is shown in live mode', () {
      expect(service.developmentOtpHint, isNull);
    });

    test('requestOtp sends POST /auth/forgot-password with email payload', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({
          'message':
              'If an account exists for this email, a password reset code has been sent.',
        }, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.requestOtp('  patient@example.com  ');

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/auth/forgot-password');
      expect(req.data, {'email': 'patient@example.com'});
    });

    test('verifyOtp sends key "code" (not "otp") and parses reset_token', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({
          'reset_token': 'opaque-single-use-token',
          'expires_in': 600,
        }, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final token = await service.verifyOtp(
        email: '  patient@example.com ',
        otp: ' 123456 ',
      );

      expect(token, 'opaque-single-use-token');
      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/auth/verify-reset-code');
      expect(req.data, isA<Map<String, dynamic>>());
      final body = req.data as Map<String, dynamic>;
      expect(body, {'email': 'patient@example.com', 'code': '123456'});
      expect(body.containsKey('code'), isTrue);
      expect(body.containsKey('otp'), isFalse);
    });

    test('verifyOtp throws ApiException when reset_token is missing or empty', () async {
      var call = 0;
      final adapter = _StubHttpClientAdapter((options) {
        call++;
        if (call == 1) {
          return _jsonBody({'expires_in': 600}, 200);
        }
        return _jsonBody({'reset_token': '   ', 'expires_in': 600}, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await expectLater(
        () => service.verifyOtp(email: 'patient@example.com', otp: '123456'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        () => service.verifyOtp(email: 'patient@example.com', otp: '123456'),
        throwsA(isA<ApiException>()),
      );
    });

    test('resetPassword sends POST /auth/reset-password with reset_token and new_password only', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return _jsonBody({
          'message': 'Password has been reset. Please log in with your new password.',
        }, 200);
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.resetPassword(
        email: 'patient@example.com',
        resetToken: 'opaque-single-use-token',
        newPassword: 'NewStrongPassword@123',
      );

      expect(adapter.requests, hasLength(1));
      final req = adapter.requests.single;
      expect(req.method, 'POST');
      expect(req.path, '/auth/reset-password');
      expect(req.data, {
        'reset_token': 'opaque-single-use-token',
        'new_password': 'NewStrongPassword@123',
      });
      expect((req.data as Map).containsKey('email'), isFalse);
    });

    test('reset_token is never stored in TokenStorage across the entire reset flow', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return switch (options.path) {
          '/auth/forgot-password' => _jsonBody({
              'message':
                  'If an account exists for this email, a password reset code has been sent.',
            }, 200),
          '/auth/verify-reset-code' => _jsonBody({
              'reset_token': 'opaque-single-use-token',
              'expires_in': 600,
            }, 200),
          '/auth/reset-password' => _jsonBody({
              'message':
                  'Password has been reset. Please log in with your new password.',
            }, 200),
          _ => _jsonBody({'detail': 'Not found'}, 404),
        };
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      await service.requestOtp('patient@example.com');
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
      expect(fakeSecureStorage.snapshot, isEmpty);

      final resetToken = await service.verifyOtp(
        email: 'patient@example.com',
        otp: '123456',
      );
      expect(resetToken, 'opaque-single-use-token');
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
      expect(fakeSecureStorage.snapshot, isEmpty);

      await service.resetPassword(
        email: 'patient@example.com',
        resetToken: resetToken,
        newPassword: 'NewStrongPassword@123',
      );
      expect(await tokenStorage.readAccess(), isNull);
      expect(await tokenStorage.readRefresh(), isNull);
      expect(fakeSecureStorage.snapshot, isEmpty);
      expect(sessionExpiredCalls, 0);
    });

    group('API error conversion to ApiException', () {
      test('400 invalid/expired OTP code maps to ApiException with backend detail', () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Invalid or expired code.'}, 400);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => service.verifyOtp(email: 'patient@example.com', otp: '000000'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having((e) => e.message, 'message', 'Invalid or expired code.'),
          ),
        );
      });

      test('400 invalid/expired reset token maps to ApiException with backend detail', () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({'detail': 'Invalid or expired reset token.'}, 400);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => service.resetPassword(
            email: 'patient@example.com',
            resetToken: 'expired-token',
            newPassword: 'NewStrongPassword@123',
          ),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 400)
                .having(
                  (e) => e.message,
                  'message',
                  'Invalid or expired reset token.',
                ),
          ),
        );
      });

      test('422 validation error maps to ApiException with isValidationError', () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'detail': [
              {
                'loc': ['body', 'code'],
                'msg': 'String should match pattern \'^[0-9]{6}\$\'',
                'type': 'string_pattern_mismatch',
              },
            ],
          }, 422);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => service.verifyOtp(email: 'patient@example.com', otp: '12345'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.statusCode, 'statusCode', 422)
                .having((e) => e.isValidationError, 'isValidationError', isTrue),
          ),
        );
      });

      test('429 SlowAPI rate limit maps to friendly ApiException without server details', () async {
        final adapter = _StubHttpClientAdapter((options) {
          return _jsonBody({
            'error': 'Rate limit exceeded: 10 per 1 minute',
          }, 429);
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => service.requestOtp('patient@example.com'),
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
      });

      test('Network timeout maps to offline ApiException', () async {
        final adapter = _StubHttpClientAdapter((options) {
          throw DioException.connectionTimeout(
            timeout: const Duration(seconds: 10),
            requestOptions: options,
          );
        });
        apiClient.rawDio.httpClientAdapter = adapter;

        await expectLater(
          () => service.requestOtp('patient@example.com'),
          throwsA(
            isA<ApiException>()
                .having((e) => e.isOffline, 'isOffline', isTrue)
                .having((e) => e.message, 'message', contains('timed out')),
          ),
        );
      });
    });

    test('Integrates cleanly with existing PasswordResetProvider contract', () async {
      final adapter = _StubHttpClientAdapter((options) {
        return switch (options.path) {
          '/auth/forgot-password' => _jsonBody({
              'message':
                  'If an account exists for this email, a password reset code has been sent.',
            }, 200),
          '/auth/verify-reset-code' => _jsonBody({
              'reset_token': 'opaque-single-use-token',
              'expires_in': 600,
            }, 200),
          '/auth/reset-password' => _jsonBody({
              'message':
                  'Password has been reset. Please log in with your new password.',
            }, 200),
          _ => _jsonBody({'detail': 'Not found'}, 404),
        };
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final provider = PasswordResetProvider(service);
      expect(provider.developmentOtpHint, isNull);

      expect(await provider.requestOtp('patient@example.com'), isTrue);
      expect(provider.email, 'patient@example.com');

      expect(await provider.verifyOtp('123456'), isTrue);
      expect(provider.isOtpVerified, isTrue);

      expect(await provider.resetPassword('NewStrongPassword@123'), isTrue);
      expect(provider.email, isNull);
      expect(provider.isOtpVerified, isFalse);
      expect(fakeSecureStorage.snapshot, isEmpty);
    });
  });

  group('ServiceRegistry & MyApp PasswordResetProvider wiring (Step 3)', () {
    late FakeSecureStorage fakeSecureStorage;
    late TokenStorage tokenStorage;
    late ApiClient apiClient;

    setUp(() {
      fakeSecureStorage = FakeSecureStorage();
      tokenStorage = TokenStorage(storage: fakeSecureStorage);
      apiClient = ApiClient(tokenStorage, () {});
    });

    test('ServiceRegistry marks AppModule.passwordReset as integrated alongside auth', () {
      final registry = ServiceRegistry.forTesting(
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );
      expect(
        registry.integratedModules,
        containsAll(<AppModule>[AppModule.auth, AppModule.passwordReset]),
      );
    });

    test('Live configuration selects ApiPasswordResetService', () {
      final registry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );

      expect(registry.useReal(AppModule.passwordReset), isTrue);
      final service = registry.passwordResetService();
      expect(service, isA<ApiPasswordResetService>());
      expect(service.developmentOtpHint, isNull);
    });

    test('Global USE_MOCKS=true selects MockPasswordResetService', () {
      final registry = ServiceRegistry.forTesting(
        useMocks: true,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );

      expect(registry.useReal(AppModule.passwordReset), isFalse);
      final service = registry.passwordResetService();
      expect(service, isA<MockPasswordResetService>());
      expect(service.developmentOtpHint, MockPasswordResetService.developmentOtp);
    });

    test('Per-module USE_MOCK_PASSWORD_RESET=true selects MockPasswordResetService while keeping auth live', () {
      final registry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (module) => module == AppModule.passwordReset,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
      );

      expect(registry.useReal(AppModule.passwordReset), isFalse);
      expect(registry.useReal(AppModule.auth), isTrue);
      expect(registry.passwordResetService(), isA<MockPasswordResetService>());
      expect(registry.authService(), isA<AuthService>());
      expect(registry.authService(), isNot(isA<MockAuthService>()));
    });

    test('Default singleton ServiceRegistry respects AppConfig flags for passwordReset', () {
      final registry = ServiceRegistry.instance..initialize();
      final expectedLive = !AppConfig.useMocks &&
          !AppConfig.useMockFor(AppModule.passwordReset);

      expect(registry.useReal(AppModule.passwordReset), expectedLive);
      if (expectedLive) {
        expect(registry.passwordResetService(), isA<ApiPasswordResetService>());
      } else {
        expect(registry.passwordResetService(), isA<MockPasswordResetService>());
      }
    });

    testWidgets('MyApp injects registry-backed live PasswordResetProvider and completes reset -> login flow without auto-login', (tester) async {
      tester.view.physicalSize = const Size(400, 900);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var currentAccountPassword = 'OldPassword@123';
      final adapter = _StubHttpClientAdapter((options) {
        final body = options.data as Map<String, dynamic>? ?? const {};
        return switch (options.path) {
          '/auth/forgot-password' => _jsonBody({
              'message':
                  'If an account exists for this email, a password reset code has been sent.',
            }, 200),
          '/auth/verify-reset-code' => body['code'] == '654321'
              ? _jsonBody({
                  'reset_token': 'live-reset-token-abc',
                  'expires_in': 600,
                }, 200)
              : _jsonBody({'detail': 'Invalid or expired code.'}, 400),
          '/auth/reset-password' => body['reset_token'] == 'live-reset-token-abc'
              ? () {
                  currentAccountPassword = body['new_password'] as String;
                  return _jsonBody({
                    'message':
                        'Password has been reset. Please log in with your new password.',
                  }, 200);
                }()
              : _jsonBody({'detail': 'Invalid or expired reset token.'}, 400),
          '/auth/login' => body['email'] == 'patient@example.com' &&
                  body['password'] == currentAccountPassword
              ? _jsonBody({
                  'access_token': 'fresh_jwt_access',
                  'refresh_token': 'fresh_jwt_refresh',
                  'token_type': 'bearer',
                  'expires_in': 3600,
                  'user': {
                    'id': 1,
                    'name': 'Sara Patient',
                    'email': 'patient@example.com',
                    'created_at': '2026-12-21T10:00:00',
                  },
                }, 200)
              : _jsonBody({'detail': 'Incorrect email or password.'}, 401),
          _ => _jsonBody({'detail': 'Not found'}, 404),
        };
      });
      apiClient.rawDio.httpClientAdapter = adapter;

      final liveRegistry = ServiceRegistry.forTesting(
        useMocks: false,
        useMockFor: (_) => false,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
        profileCache: ProfileCache(storage: fakeSecureStorage),
      );

      final authProvider = AuthProvider(liveRegistry.authService());
      await authProvider.initialize();
      final passwordResetProvider =
          PasswordResetProvider(liveRegistry.passwordResetService());

      await tester.pumpWidget(
        MyApp(
          authProvider: authProvider,
          passwordResetProvider: passwordResetProvider,
        ),
      );
      await tester.pumpAndSettle();

      // Verify MyApp exposes the exact injected PasswordResetProvider (live service).
      final resolvedResetProvider = Provider.of<PasswordResetProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(resolvedResetProvider, same(passwordResetProvider));
      expect(resolvedResetProvider.developmentOtpHint, isNull);
      expect(find.byType(LoginScreen), findsOneWidget);

      // Step 1: Open Forgot Password and request code.
      await tester.tap(find.text('Forgot Password?'));
      await tester.pumpAndSettle();
      expect(find.byType(ForgotPasswordScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('forgot_password_email_field')),
        'patient@example.com',
      );
      await tester.tap(find.byKey(const Key('forgot_password_submit_button')));
      await tester.pumpAndSettle();

      // Step 2: OTP screen has NO development banner in live mode, and rejects mock '123456' (no fallback to mock!).
      expect(find.byType(OtpVerificationScreen), findsOneWidget);
      expect(find.byKey(const Key('otp_dev_banner')), findsNothing);

      await tester.enterText(find.byKey(const Key('otp_field')), '123456');
      await tester.tap(find.byKey(const Key('otp_verify_button')));
      await tester.pumpAndSettle();
      expect(find.text('Invalid or expired code.'), findsOneWidget);
      expect(find.byType(ResetPasswordScreen), findsNothing);

      // Enter the live backend OTP ('654321').
      await tester.enterText(find.byKey(const Key('otp_field')), '654321');
      await tester.tap(find.byKey(const Key('otp_verify_button')));
      await tester.pumpAndSettle();
      expect(find.byType(ResetPasswordScreen), findsOneWidget);
      expect(fakeSecureStorage.snapshot, isEmpty); // reset_token never in TokenStorage

      // Step 3: Set new password.
      await tester.enterText(
        find.byKey(const Key('reset_new_password_field')),
        'NewStrong@2026',
      );
      await tester.enterText(
        find.byKey(const Key('reset_confirm_password_field')),
        'NewStrong@2026',
      );
      await tester.ensureVisible(find.byKey(const Key('reset_submit_button')));
      await tester.tap(find.byKey(const Key('reset_submit_button')));
      await tester.pumpAndSettle();

      // Lands on success screen, NOT logged in, TokenStorage still empty, reset state cleared.
      expect(find.byType(PasswordResetSuccessScreen), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);
      expect(authProvider.isAuthenticated, isFalse);
      expect(fakeSecureStorage.snapshot, isEmpty);
      expect(passwordResetProvider.email, isNull);
      expect(passwordResetProvider.isOtpVerified, isFalse);

      // Step 4: Return to Login and sign in with the new password.
      await tester.tap(find.byKey(const Key('reset_success_login_button')));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('login_email_field')),
        'patient@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('login_password_field')),
        'NewStrong@2026',
      );
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(authProvider.isAuthenticated, isTrue);
      expect(find.byType(MainShell), findsOneWidget);
      expect(await tokenStorage.readAccess(), 'fresh_jwt_access');
      expect(await tokenStorage.readRefresh(), 'fresh_jwt_refresh');
    });

    testWidgets('MyApp default fallback still uses MockPasswordResetService when constructed without arguments', (tester) async {
      await tester.pumpWidget(const MyApp());
      await tester.pumpAndSettle();

      final resolvedResetProvider = Provider.of<PasswordResetProvider>(
        tester.element(find.byType(MaterialApp)),
        listen: false,
      );
      expect(
        resolvedResetProvider.developmentOtpHint,
        MockPasswordResetService.developmentOtp,
      );
    });
  });
}
