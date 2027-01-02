import 'package:flutter/foundation.dart';

import '../../services/analytics_service.dart';
import '../../services/api_analytics_service.dart';
import '../../services/api_dashboard_service.dart';
import '../../services/api_exercise_service.dart';
import '../../services/api_glucose_service.dart';
import '../../services/api_meal_service.dart';
import '../../services/api_medication_service.dart';
import '../../services/api_notification_service.dart';
import '../../services/api_risk_service.dart';
import '../../services/api_water_service.dart';
import '../../services/auth_service.dart';
import '../../services/dashboard_service.dart';
import '../../services/exercise_service.dart';
import '../../services/glucose_service.dart';
import '../../services/meal_service.dart';
import '../../services/medication_service.dart';
import '../../services/mock_analytics_service.dart';
import '../../services/mock_auth_service.dart';
import '../../services/mock_dashboard_service.dart';
import '../../services/mock_exercise_service.dart';
import '../../services/mock_glucose_service.dart';
import '../../services/mock_meal_service.dart';
import '../../services/mock_medication_service.dart';
import '../../services/mock_notification_service.dart';
import '../../services/mock_password_reset_service.dart';
import '../../services/mock_risk_service.dart';
import '../../services/mock_water_service.dart';
import '../../services/notification_service.dart';
import '../../services/password_reset_service.dart';
import '../../services/profile_cache.dart';
import '../../services/risk_service.dart';
import '../../services/water_service.dart';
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
  ServiceRegistry._({
    bool? useMocksOverride,
    bool Function(AppModule module)? useMockForOverride,
    TokenStorage? tokenStorage,
    ApiClient? apiClient,
    ProfileCache? profileCache,
  })  : _useMocksOverride = useMocksOverride,
        _useMockForOverride = useMockForOverride,
        _tokenStorage = tokenStorage,
        _apiClient = apiClient,
        _profileCache = profileCache,
        _initialized = tokenStorage != null && apiClient != null;

  /// Creates an isolated [ServiceRegistry] instance for unit testing
  /// mock-vs-live selection without mutating the global singleton.
  @visibleForTesting
  factory ServiceRegistry.forTesting({
    bool? useMocks,
    bool Function(AppModule module)? useMockFor,
    TokenStorage? tokenStorage,
    ApiClient? apiClient,
    ProfileCache? profileCache,
  }) =>
      ServiceRegistry._(
        useMocksOverride: useMocks,
        useMockForOverride: useMockFor,
        tokenStorage: tokenStorage,
        apiClient: apiClient,
        profileCache: profileCache,
      );

  /// Lazy singleton accessor; does not allocate networking dependencies until
  /// [initialize] is called.
  static final ServiceRegistry instance = ServiceRegistry._();

  final bool? _useMocksOverride;
  final bool Function(AppModule module)? _useMockForOverride;

  bool _initialized = false;
  TokenStorage? _tokenStorage;
  ApiClient? _apiClient;
  final ProfileCache? _profileCache;

  /// Hook invoked when [ApiClient] fails to refresh an expired session.
  ///
  /// Re-settable after [initialize]; forwarded through an internal trampoline
  /// because [ApiClient] requires a non-nullable callback at construction.
  VoidCallback? onSessionExpired;

  /// Modules that have been integrated with live backend services.
  final Set<AppModule> integratedModules = const <AppModule>{
    AppModule.auth,
    AppModule.passwordReset,
    AppModule.dashboard,
    AppModule.glucose,
    AppModule.water,
    AppModule.exercise,
    AppModule.medication,
    AppModule.meal,
    AppModule.notification,
    AppModule.risk,
    AppModule.analytics,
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
      !(_useMocksOverride ?? AppConfig.useMocks) &&
      !(_useMockForOverride?.call(module) ?? AppConfig.useMockFor(module));

  /// Returns the active [AuthService] implementation based on [useReal].
  AuthService authService() => useReal(AppModule.auth)
      ? AuthService(apiClient, tokenStorage, profileCache: _profileCache)
      : MockAuthService();

  /// Returns the active [PasswordResetService] implementation based on [useReal].
  PasswordResetService passwordResetService() =>
      useReal(AppModule.passwordReset)
          ? ApiPasswordResetService(apiClient)
          : MockPasswordResetService();

  /// Returns the active [DashboardService] implementation based on [useReal].
  DashboardService dashboardService() => useReal(AppModule.dashboard)
      ? ApiDashboardService(apiClient)
      : MockDashboardService();

  /// Returns the active [GlucoseService] implementation based on [useReal].
  GlucoseService glucoseService() => useReal(AppModule.glucose)
      ? ApiGlucoseService(apiClient)
      : MockGlucoseService();

  /// Returns the active [WaterService] implementation based on [useReal].
  WaterService waterService() => useReal(AppModule.water)
      ? ApiWaterService(apiClient)
      : MockWaterService();

  /// Returns the active [ExerciseService] implementation based on [useReal].
  ExerciseService exerciseService() => useReal(AppModule.exercise)
      ? ApiExerciseService(apiClient)
      : MockExerciseService();

  /// Returns the active [MedicationService] implementation based on [useReal].
  MedicationService medicationService() => useReal(AppModule.medication)
      ? ApiMedicationService(apiClient)
      : MockMedicationService();

  /// Returns the active [MealService] implementation based on [useReal].
  MealService mealService() => useReal(AppModule.meal)
      ? ApiMealService(apiClient)
      : MockMealService();

  /// Returns the active [NotificationService] implementation based on [useReal].
  NotificationService notificationService() => useReal(AppModule.notification)
      ? ApiNotificationService(apiClient)
      : MockNotificationService();

  /// Returns the active [RiskService] implementation based on [useReal].
  RiskService riskService() => useReal(AppModule.risk)
      ? ApiRiskService(apiClient)
      : MockRiskService();

  /// Returns the active [AnalyticsService] implementation based on [useReal].
  AnalyticsService analyticsService() => useReal(AppModule.analytics)
      ? ApiAnalyticsService(apiClient)
      : MockAnalyticsService();

  void _dispatchSessionExpired() => onSessionExpired?.call();
}
