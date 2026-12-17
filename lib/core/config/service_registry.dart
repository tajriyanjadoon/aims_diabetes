import 'package:flutter/foundation.dart';

import '../../services/auth_service.dart';
import '../../services/mock_auth_service.dart';
import '../network/api_client.dart';
import '../network/token_storage.dart';
import 'app_config.dart';

/// Lazily-constructed composition root owning the shared networking stack
/// ([TokenStorage] and [ApiClient]) and centralizing real-vs-mock selection.
///
/// The private constructor intentionally performs no work so importing this
/// file (or `main.dart`) in widget tests never touches secure storage or Dio.
/// Call [initialize] once from `main()` before accessing [tokenStorage] or
/// [apiClient].
class ServiceRegistry {
  ServiceRegistry._();

  /// Lazy singleton accessor; does not allocate networking dependencies until
  /// [initialize] is called.
  static final ServiceRegistry instance = ServiceRegistry._();

  bool _initialized = false;
  TokenStorage? _tokenStorage;
  ApiClient? _apiClient;

  /// Hook invoked when [ApiClient] fails to refresh an expired session.
  ///
  /// Re-settable after [initialize]; forwarded through an internal trampoline
  /// because [ApiClient] requires a non-nullable callback at construction.
  VoidCallback? onSessionExpired;

  /// Modules that have been integrated with live backend services.
  final Set<AppModule> integratedModules = const <AppModule>{
    AppModule.auth,
  };

  /// Idempotently constructs the single shared [TokenStorage] and [ApiClient]
  /// instances wired together via [_dispatchSessionExpired].
  void initialize() {
    if (_initialized) return;
    final storage = TokenStorage();
    _tokenStorage = storage;
    _apiClient = ApiClient(storage, _dispatchSessionExpired);
    _initialized = true;
  }

  /// Shared secure storage for JWT access and refresh tokens.
  TokenStorage get tokenStorage {
    assert(
      _initialized,
      'ServiceRegistry.initialize() must be called before accessing tokenStorage.',
    );
    final storage = _tokenStorage;
    if (storage == null) {
      throw StateError(
        'ServiceRegistry.initialize() must be called before accessing tokenStorage.',
      );
    }
    return storage;
  }

  /// Shared Dio-backed HTTP client configured with token injection and refresh.
  ApiClient get apiClient {
    assert(
      _initialized,
      'ServiceRegistry.initialize() must be called before accessing apiClient.',
    );
    final client = _apiClient;
    if (client == null) {
      throw StateError(
        'ServiceRegistry.initialize() must be called before accessing apiClient.',
      );
    }
    return client;
  }

  /// Returns `true` only when [module] is in [integratedModules] and neither
  /// [AppConfig.useMocks] nor [AppConfig.useMockFor] forces mock mode.
  bool useReal(AppModule module) =>
      integratedModules.contains(module) &&
      !AppConfig.useMocks &&
      !AppConfig.useMockFor(module);

  /// Returns the active [AuthService] implementation based on [useReal].
  AuthService authService() => useReal(AppModule.auth)
      ? AuthService(apiClient, tokenStorage)
      : MockAuthService();

  void _dispatchSessionExpired() => onSessionExpired?.call();
}
