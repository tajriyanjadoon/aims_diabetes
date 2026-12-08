import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../providers/analytics_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/chat_history_provider.dart';
import '../../providers/chat_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/glucose_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/notification_provider.dart';
import '../../providers/password_reset_provider.dart';
import '../../providers/risk_provider.dart';
import '../../providers/settings_provider.dart';
import '../../providers/vision_provider.dart';
import '../../providers/water_provider.dart';

/// Clears all user-scoped module providers and logs out via [AuthProvider].
///
/// Each module provider lookup is guarded against [ProviderNotFoundException]
/// so isolated widget tests that only mount a subset of providers still work.
Future<void> performLogout(BuildContext context) {
  try {
    context.read<DashboardProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without DashboardProvider.
  }
  try {
    context.read<GlucoseProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without GlucoseProvider.
  }
  try {
    context.read<WaterProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without WaterProvider.
  }
  try {
    context.read<ExerciseProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without ExerciseProvider.
  }
  try {
    context.read<MedicationProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without MedicationProvider.
  }
  try {
    context.read<MealProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without MealProvider.
  }
  try {
    context.read<SettingsProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without SettingsProvider.
  }
  try {
    context.read<ChatProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without ChatProvider.
  }
  try {
    context.read<ChatHistoryProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without ChatHistoryProvider.
  }
  try {
    context.read<RiskProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without RiskProvider.
  }
  try {
    context.read<NotificationProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without NotificationProvider.
  }
  try {
    context.read<AnalyticsProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without AnalyticsProvider.
  }
  try {
    context.read<VisionProvider>().clear();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without VisionProvider.
  }
  try {
    context.read<PasswordResetProvider>().reset();
  } on ProviderNotFoundException catch (_) {
    // Allows isolated widget tests to run without PasswordResetProvider.
  }
  return context.read<AuthProvider>().logout();
}
