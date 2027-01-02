/// Modules that have a real-backend + local-mock service pair.
///
/// Modules without a real/mock service split (`settings`, `voice`) are
/// intentionally excluded.
enum AppModule {
  auth,
  dashboard,
  glucose,
  water,
  exercise,
  medication,
  meal,
  chat,
  chatHistory,
  risk,
  notification,
  analytics,
  vision,
  passwordReset,
}

/// Compile-time feature flags controlling mock vs. live service selection.
///
/// Override at build/run time via `--dart-define`:
/// - `--dart-define=USE_MOCKS=true` forces every module to use its mock.
/// - `--dart-define=USE_MOCK_<MODULE>=true` forces a single module to mock.
abstract final class AppConfig {
  /// Global master switch: `true` forces all modules onto mock services.
  static const bool useMocks = bool.fromEnvironment(
    'USE_MOCKS',
    defaultValue: false,
  );

  static const bool _useMockAuth = bool.fromEnvironment(
    'USE_MOCK_AUTH',
    defaultValue: false,
  );
  static const bool _useMockDashboard = bool.fromEnvironment(
    'USE_MOCK_DASHBOARD',
    defaultValue: false,
  );
  static const bool _useMockGlucose = bool.fromEnvironment(
    'USE_MOCK_GLUCOSE',
    defaultValue: false,
  );
  static const bool _useMockWater = bool.fromEnvironment(
    'USE_MOCK_WATER',
    defaultValue: false,
  );
  static const bool _useMockExercise = bool.fromEnvironment(
    'USE_MOCK_EXERCISE',
    defaultValue: false,
  );
  static const bool _useMockMedication = bool.fromEnvironment(
    'USE_MOCK_MEDICATION',
    defaultValue: false,
  );
  static const bool _useMockMeal = bool.fromEnvironment(
    'USE_MOCK_MEAL',
    defaultValue: false,
  );
  static const bool _useMockChat = bool.fromEnvironment(
    'USE_MOCK_CHAT',
    defaultValue: false,
  );
  static const bool _useMockChatHistory = bool.fromEnvironment(
    'USE_MOCK_CHAT_HISTORY',
    defaultValue: false,
  );
  static const bool _useMockRisk = bool.fromEnvironment(
    'USE_MOCK_RISK',
    defaultValue: false,
  );
  static const bool _useMockNotification = bool.fromEnvironment(
    'USE_MOCK_NOTIFICATION',
    defaultValue: false,
  );
  static const bool _useMockAnalytics = bool.fromEnvironment(
    'USE_MOCK_ANALYTICS',
    defaultValue: false,
  );
  static const bool _useMockVision = bool.fromEnvironment(
    'USE_MOCK_VISION',
    defaultValue: false,
  );
  static const bool _useMockPasswordReset = bool.fromEnvironment(
    'USE_MOCK_PASSWORD_RESET',
    defaultValue: false,
  );

  /// Returns whether [module] is explicitly forced to mock mode via its
  /// per-module `--dart-define=USE_MOCK_<MODULE>` flag.
  static bool useMockFor(AppModule module) => switch (module) {
        AppModule.auth => _useMockAuth,
        AppModule.dashboard => _useMockDashboard,
        AppModule.glucose => _useMockGlucose,
        AppModule.water => _useMockWater,
        AppModule.exercise => _useMockExercise,
        AppModule.medication => _useMockMedication,
        AppModule.meal => _useMockMeal,
        AppModule.chat => _useMockChat,
        AppModule.chatHistory => _useMockChatHistory,
        AppModule.risk => _useMockRisk,
        AppModule.notification => _useMockNotification,
        AppModule.analytics => _useMockAnalytics,
        AppModule.vision => _useMockVision,
        AppModule.passwordReset => _useMockPasswordReset,
      };
}
