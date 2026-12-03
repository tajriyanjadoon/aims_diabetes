import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/utils/logout_helper.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/settings_provider.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';

void main() {
  group('AuthProvider.updateProfile + MockAuthService', () {
    test('updates profile fields and notifies listeners', () async {
      final service = MockAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      var notifications = 0;
      auth.addListener(() => notifications++);

      final ok = await auth.updateProfile(
        name: 'Ayesha Khan',
        age: 35,
        gender: 'Female',
        diabetesType: 'Prediabetes',
      );

      expect(ok, isTrue);
      expect(auth.isSaving, isFalse);
      expect(auth.errorMessage, isNull);
      expect(auth.currentUser?.name, 'Ayesha Khan');
      expect(auth.currentUser?.age, 35);
      expect(auth.currentUser?.gender, 'Female');
      expect(auth.currentUser?.diabetesType, 'Prediabetes');
      expect(notifications, greaterThanOrEqualTo(2));
    });

    test('recomputes BMI and WHO category when height or weight changes', () async {
      final service = MockAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      // Normal: 65 kg / (1.70 m)^2 = 22.491... -> 22.5 (Normal)
      final normalOk = await auth.updateProfile(heightCm: 170.0, weightKg: 65.0);
      expect(normalOk, isTrue);
      expect(auth.currentUser?.bmi, 22.5);
      expect(auth.currentUser?.bmiCategory, 'Normal');

      // Overweight (matches dummyUser): 68 kg / (1.65 m)^2 = 24.977... -> 25.0 (Overweight)
      final overweightOk = await auth.updateProfile(heightCm: 165.0, weightKg: 68.0);
      expect(overweightOk, isTrue);
      expect(auth.currentUser?.bmi, 25.0);
      expect(auth.currentUser?.bmiCategory, 'Overweight');

      // Underweight: 52 kg / (1.75 m)^2 = 16.979... -> 17.0 (Underweight)
      final underweightOk = await auth.updateProfile(heightCm: 175.0, weightKg: 52.0);
      expect(underweightOk, isTrue);
      expect(auth.currentUser?.bmi, 17.0);
      expect(auth.currentUser?.bmiCategory, 'Underweight');

      // Obese: 92 kg / (1.70 m)^2 = 31.833... -> 31.8 (Obese)
      final obeseOk = await auth.updateProfile(heightCm: 170.0, weightKg: 92.0);
      expect(obeseOk, isTrue);
      expect(auth.currentUser?.bmi, 31.8);
      expect(auth.currentUser?.bmiCategory, 'Obese');
    });

    test('email change updates stored credential so logout -> login with new email succeeds', () async {
      final service = MockAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      const newEmail = 'sara.updated@example.com';
      final ok = await auth.updateProfile(email: newEmail);
      expect(ok, isTrue);
      expect(auth.currentUser?.email, newEmail);

      await auth.logout();
      expect(auth.isAuthenticated, isFalse);

      // Old email no longer logs in.
      final oldLoginOk = await auth.login(
        email: dummyUser.email,
        password: dummyUserPassword,
      );
      expect(oldLoginOk, isFalse);

      // New email logs in and restores updated profile.
      final newLoginOk = await auth.login(
        email: newEmail,
        password: dummyUserPassword,
      );
      expect(newLoginOk, isTrue);
      expect(auth.currentUser?.email, newEmail);
    });

    test('sets errorMessage and returns false when service fails', () async {
      final service = MockAuthService(simulateError: true);
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      final ok = await auth.updateProfile(name: 'Should Fail');

      expect(ok, isFalse);
      expect(auth.isSaving, isFalse);
      expect(auth.errorMessage, isNotNull);
      expect(auth.currentUser?.name, dummyUser.name);
    });
  });

  group('SettingsProvider', () {
    test('exposes expected default values', () {
      final settings = SettingsProvider();

      expect(settings.glucoseUnit, 'mg/dL');
      expect(settings.language, 'English');
      expect(settings.medicationReminders, isTrue);
      expect(settings.glucoseAlerts, isTrue);
      expect(settings.waterReminders, isFalse);
    });

    test('each setter updates value and notifies listeners', () {
      final settings = SettingsProvider();
      var notifications = 0;
      settings.addListener(() => notifications++);

      settings.setGlucoseUnit('mmol/L');
      expect(settings.glucoseUnit, 'mmol/L');
      expect(notifications, 1);

      settings.setLanguage('Urdu');
      expect(settings.language, 'Urdu');
      expect(notifications, 2);

      settings.setMedicationReminders(false);
      expect(settings.medicationReminders, isFalse);
      expect(notifications, 3);

      settings.setGlucoseAlerts(false);
      expect(settings.glucoseAlerts, isFalse);
      expect(notifications, 4);

      settings.setWaterReminders(true);
      expect(settings.waterReminders, isTrue);
      expect(notifications, 5);
    });

    test('clear() restores all defaults and notifies listeners', () {
      final settings = SettingsProvider();
      settings.setGlucoseUnit('mmol/L');
      settings.setLanguage('Urdu');
      settings.setMedicationReminders(false);
      settings.setGlucoseAlerts(false);
      settings.setWaterReminders(true);

      var notifications = 0;
      settings.addListener(() => notifications++);

      settings.clear();

      expect(settings.glucoseUnit, 'mg/dL');
      expect(settings.language, 'English');
      expect(settings.medicationReminders, isTrue);
      expect(settings.glucoseAlerts, isTrue);
      expect(settings.waterReminders, isFalse);
      expect(notifications, 1);
    });
  });

  group('performLogout helper', () {
    testWidgets('clears SettingsProvider, DashboardProvider, and logs out AuthProvider', (tester) async {
      final auth = AuthProvider(MockAuthService());
      final dashboard = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      final settings = SettingsProvider()
        ..setGlucoseUnit('mmol/L')
        ..setWaterReminders(true);

      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      await dashboard.loadDashboard();

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            ChangeNotifierProvider<AuthProvider>.value(value: auth),
            ChangeNotifierProvider<DashboardProvider>.value(value: dashboard),
            ChangeNotifierProvider<SettingsProvider>.value(value: settings),
          ],
          child: MaterialApp(
            home: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () => performLogout(context),
                child: const Text('Logout'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Logout'));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isFalse);
      expect(dashboard.hasLoaded, isFalse);
      expect(settings.glucoseUnit, 'mg/dL');
      expect(settings.waterReminders, isFalse);
    });
  });
}
