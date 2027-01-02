import 'package:flutter/material.dart';
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:provider/provider.dart';

import 'core/config/service_registry.dart';
import 'core/routes/auth_gate.dart';
import 'core/theme/app_theme.dart';
import 'providers/analytics_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/chat_history_provider.dart';
import 'providers/chat_provider.dart';
import 'providers/dashboard_provider.dart';
import 'providers/exercise_provider.dart';
import 'providers/glucose_provider.dart';
import 'providers/meal_provider.dart';
import 'providers/medication_provider.dart';
import 'providers/notification_provider.dart';
import 'providers/password_reset_provider.dart';
import 'providers/risk_provider.dart';
import 'providers/settings_provider.dart';
import 'providers/vision_provider.dart';
import 'providers/water_provider.dart';

void main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  final registry = ServiceRegistry.instance..initialize();
  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  final authProvider = AuthProvider(registry.authService())..initialize();
  final passwordResetProvider =
      PasswordResetProvider(registry.passwordResetService());
  final dashboardProvider = DashboardProvider(registry.dashboardService());
  final glucoseProvider = GlucoseProvider(registry.glucoseService());
  final waterProvider = WaterProvider(registry.waterService());
  final exerciseProvider = ExerciseProvider(registry.exerciseService());
  final medicationProvider = MedicationProvider(registry.medicationService());
  final mealProvider = MealProvider(registry.mealService());
  final notificationProvider =
      NotificationProvider(registry.notificationService());
  final riskProvider = RiskProvider(registry.riskService());
  final analyticsProvider = AnalyticsProvider(registry.analyticsService());
  registry.onSessionExpired = authProvider.onSessionExpired;

  runApp(
    MyApp(
      authProvider: authProvider,
      passwordResetProvider: passwordResetProvider,
      dashboardProvider: dashboardProvider,
      glucoseProvider: glucoseProvider,
      waterProvider: waterProvider,
      exerciseProvider: exerciseProvider,
      medicationProvider: medicationProvider,
      mealProvider: mealProvider,
      notificationProvider: notificationProvider,
      riskProvider: riskProvider,
      analyticsProvider: analyticsProvider,
    ),
  );

  // Keep the splash screen visible for ~2.5 seconds (2-3 seconds)
  await Future.delayed(const Duration(milliseconds: 2500));
  FlutterNativeSplash.remove();
}

class MyApp extends StatelessWidget {
  const MyApp({
    super.key,
    this.authProvider,
    this.passwordResetProvider,
    this.dashboardProvider,
    this.glucoseProvider,
    this.waterProvider,
    this.exerciseProvider,
    this.medicationProvider,
    this.mealProvider,
    this.settingsProvider,
    this.chatProvider,
    this.chatHistoryProvider,
    this.riskProvider,
    this.notificationProvider,
    this.analyticsProvider,
    this.visionProvider,
  });

  /// Optional [AuthProvider] instance for testing and custom injection.
  final AuthProvider? authProvider;

  /// Optional [PasswordResetProvider] instance for testing and custom injection.
  final PasswordResetProvider? passwordResetProvider;

  /// Optional [DashboardProvider] instance for testing and custom injection.
  final DashboardProvider? dashboardProvider;

  /// Optional [GlucoseProvider] instance for testing and custom injection.
  final GlucoseProvider? glucoseProvider;

  /// Optional [WaterProvider] instance for testing and custom injection.
  final WaterProvider? waterProvider;

  /// Optional [ExerciseProvider] instance for testing and custom injection.
  final ExerciseProvider? exerciseProvider;

  /// Optional [MedicationProvider] instance for testing and custom injection.
  final MedicationProvider? medicationProvider;

  /// Optional [MealProvider] instance for testing and custom injection.
  final MealProvider? mealProvider;

  /// Optional [SettingsProvider] instance for testing and custom injection.
  final SettingsProvider? settingsProvider;

  /// Optional [ChatProvider] instance for testing and custom injection.
  final ChatProvider? chatProvider;

  /// Optional [ChatHistoryProvider] instance for testing and custom injection.
  final ChatHistoryProvider? chatHistoryProvider;

  /// Optional [RiskProvider] instance for testing and custom injection.
  final RiskProvider? riskProvider;

  /// Optional [NotificationProvider] instance for testing and custom injection.
  final NotificationProvider? notificationProvider;

  /// Optional [AnalyticsProvider] instance for testing and custom injection.
  final AnalyticsProvider? analyticsProvider;

  /// Optional [VisionProvider] instance for testing and custom injection.
  final VisionProvider? visionProvider;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        if (authProvider != null)
          ChangeNotifierProvider<AuthProvider>.value(value: authProvider!)
        else
          ChangeNotifierProvider<AuthProvider>(
            create: (_) => AuthProvider()..initialize(),
          ),
        if (passwordResetProvider != null)
          ChangeNotifierProvider<PasswordResetProvider>.value(
            value: passwordResetProvider!,
          )
        else
          ChangeNotifierProvider<PasswordResetProvider>(
            create: (_) => PasswordResetProvider(),
          ),
        if (dashboardProvider != null)
          ChangeNotifierProvider<DashboardProvider>.value(
            value: dashboardProvider!,
          )
        else
          ChangeNotifierProvider<DashboardProvider>(
            create: (_) => DashboardProvider(),
          ),
        if (glucoseProvider != null)
          ChangeNotifierProvider<GlucoseProvider>.value(
            value: glucoseProvider!,
          )
        else
          ChangeNotifierProvider<GlucoseProvider>(
            create: (_) => GlucoseProvider(),
          ),
        if (waterProvider != null)
          ChangeNotifierProvider<WaterProvider>.value(
            value: waterProvider!,
          )
        else
          ChangeNotifierProvider<WaterProvider>(
            create: (_) => WaterProvider(),
          ),
        if (exerciseProvider != null)
          ChangeNotifierProvider<ExerciseProvider>.value(
            value: exerciseProvider!,
          )
        else
          ChangeNotifierProvider<ExerciseProvider>(
            create: (_) => ExerciseProvider(),
          ),
        if (medicationProvider != null)
          ChangeNotifierProvider<MedicationProvider>.value(
            value: medicationProvider!,
          )
        else
          ChangeNotifierProvider<MedicationProvider>(
            create: (_) => MedicationProvider(),
          ),
        if (mealProvider != null)
          ChangeNotifierProvider<MealProvider>.value(
            value: mealProvider!,
          )
        else
          ChangeNotifierProvider<MealProvider>(
            create: (_) => MealProvider(),
          ),
        if (settingsProvider != null)
          ChangeNotifierProvider<SettingsProvider>.value(
            value: settingsProvider!,
          )
        else
          ChangeNotifierProvider<SettingsProvider>(
            create: (_) => SettingsProvider(),
          ),
        if (chatProvider != null)
          ChangeNotifierProvider<ChatProvider>.value(
            value: chatProvider!,
          )
        else
          ChangeNotifierProvider<ChatProvider>(
            create: (_) => ChatProvider(),
          ),
        if (chatHistoryProvider != null)
          ChangeNotifierProvider<ChatHistoryProvider>.value(
            value: chatHistoryProvider!,
          )
        else
          ChangeNotifierProvider<ChatHistoryProvider>(
            create: (_) => ChatHistoryProvider(),
          ),
        if (riskProvider != null)
          ChangeNotifierProvider<RiskProvider>.value(
            value: riskProvider!,
          )
        else
          ChangeNotifierProvider<RiskProvider>(
            create: (_) => RiskProvider(),
          ),
        if (notificationProvider != null)
          ChangeNotifierProvider<NotificationProvider>.value(
            value: notificationProvider!,
          )
        else
          ChangeNotifierProvider<NotificationProvider>(
            create: (_) => NotificationProvider(),
          ),
        if (analyticsProvider != null)
          ChangeNotifierProvider<AnalyticsProvider>.value(
            value: analyticsProvider!,
          )
        else
          ChangeNotifierProvider<AnalyticsProvider>(
            create: (_) => AnalyticsProvider(),
          ),
        if (visionProvider != null)
          ChangeNotifierProvider<VisionProvider>.value(
            value: visionProvider!,
          )
        else
          ChangeNotifierProvider<VisionProvider>(
            create: (_) => VisionProvider(),
          ),
      ],
      child: MaterialApp(
        title: 'AIMSD',
        theme: AppTheme.light,
        darkTheme: AppTheme.dark,
        themeMode: ThemeMode.system,
        debugShowCheckedModeBanner: false,
        home: const AuthGate(),
      ),
    );
  }
}
