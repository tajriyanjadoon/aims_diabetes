import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/routes/auth_gate.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/settings_provider.dart';
import 'package:aims_diabetes/screens/authentication/login_screen.dart';
import 'package:aims_diabetes/screens/profile/edit_profile_screen.dart';
import 'package:aims_diabetes/screens/profile/settings_screen.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';

class _SettingsStubAuthService implements AuthService {
  _SettingsStubAuthService({this.changePasswordError});

  Exception? changePasswordError;
  int changePasswordCalls = 0;
  int logoutCalls = 0;
  String? lastCurrentPassword;
  String? lastNewPassword;

  @override
  Future<UserModel?> getCachedUser() async => null;

  @override
  Future<UserModel> getCurrentUser() async => dummyUser;

  @override
  Future<bool> hasSession() async => true;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async =>
      dummyUser;

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
  }) async =>
      dummyUser;

  @override
  Future<void> logout() async {
    logoutCalls++;
  }

  @override
  Future<void> refreshToken() async {}

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    changePasswordCalls++;
    lastCurrentPassword = currentPassword;
    lastNewPassword = newPassword;
    if (changePasswordError != null) {
      throw changePasswordError!;
    }
  }

  @override
  Future<UserModel> updateProfile({
    String? name,
    String? email,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? diabetesType,
  }) async =>
      dummyUser;
}

Widget _wrapSettings({
  required AuthProvider auth,
  required SettingsProvider settings,
  Widget? home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<DashboardProvider>(
        create: (_) => DashboardProvider(
          MockDashboardService(simulatedDelay: Duration.zero),
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: home ?? const SettingsScreen(),
    ),
  );
}

void main() {
  group('SettingsScreen widget tests', () {
    testWidgets('renders all sections and default values', (tester) async {
      final auth = AuthProvider(_SettingsStubAuthService());
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('ACCOUNT'), findsOneWidget);
      expect(find.text('Edit profile'), findsOneWidget);
      expect(find.text('Change password'), findsOneWidget);
      expect(find.text('PREFERENCES'), findsOneWidget);
      expect(find.text('Glucose units'), findsOneWidget);
      expect(find.text('mg/dL'), findsOneWidget);
      expect(find.text('Language'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
      expect(find.text('NOTIFICATIONS'), findsOneWidget);
      expect(find.text('Medication reminders'), findsOneWidget);
      expect(find.text('Glucose alerts'), findsOneWidget);
      expect(find.text('Water reminders'), findsOneWidget);
      expect(find.text('SUPPORT'), findsOneWidget);
      expect(find.text('Help & support'), findsOneWidget);
      expect(find.text('Privacy & data'), findsOneWidget);
      expect(find.byKey(const Key('settings_logout_button')), findsOneWidget);
    });

    testWidgets('each notification switch toggles its SettingsProvider field', (tester) async {
      final auth = AuthProvider(_SettingsStubAuthService());
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      expect(settings.medicationReminders, isTrue);
      expect(settings.glucoseAlerts, isTrue);
      expect(settings.waterReminders, isFalse);

      await tester.ensureVisible(
        find.byKey(const Key('settings_medication_reminders_switch')),
      );
      await tester.tap(
        find.byKey(const Key('settings_medication_reminders_switch')),
      );
      await tester.pumpAndSettle();
      expect(settings.medicationReminders, isFalse);

      await tester.tap(find.byKey(const Key('settings_glucose_alerts_switch')));
      await tester.pumpAndSettle();
      expect(settings.glucoseAlerts, isFalse);

      await tester.tap(
        find.byKey(const Key('settings_water_reminders_switch')),
      );
      await tester.pumpAndSettle();
      expect(settings.waterReminders, isTrue);
    });

    testWidgets('glucose units and language sheets update SettingsProvider and row labels', (tester) async {
      final auth = AuthProvider(_SettingsStubAuthService());
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      // Glucose units: mg/dL -> mmol/L
      await tester.tap(find.byKey(const Key('settings_glucose_units_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('mmol/L'));
      await tester.pumpAndSettle();

      expect(settings.glucoseUnit, 'mmol/L');
      expect(find.text('mmol/L'), findsOneWidget);

      // Language: English -> Urdu
      await tester.tap(find.byKey(const Key('settings_language_row')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Urdu'));
      await tester.pumpAndSettle();

      expect(settings.language, 'Urdu');
      expect(find.text('Urdu'), findsOneWidget);
    });

    testWidgets('change password sheet validates mismatch and submits on valid input', (tester) async {
      final service = _SettingsStubAuthService();
      final auth = AuthProvider(service);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_change_password_row')));
      await tester.pumpAndSettle();

      // Mismatch blocks submission
      await tester.enterText(
        find.byKey(const Key('change_password_current_field')),
        'OldPass@1',
      );
      await tester.enterText(
        find.byKey(const Key('change_password_new_field')),
        'NewPass@2026',
      );
      await tester.enterText(
        find.byKey(const Key('change_password_confirm_field')),
        'Different@2026',
      );

      await tester.ensureVisible(
        find.byKey(const Key('change_password_submit_button')),
      );
      await tester.tap(find.byKey(const Key('change_password_submit_button')));
      await tester.pumpAndSettle();

      expect(service.changePasswordCalls, 0);
      expect(find.text('Passwords do not match'), findsOneWidget);

      // Matching strong password succeeds, closes sheet, shows SnackBar
      await tester.enterText(
        find.byKey(const Key('change_password_confirm_field')),
        'NewPass@2026',
      );
      await tester.tap(find.byKey(const Key('change_password_submit_button')));
      await tester.pumpAndSettle();

      expect(service.changePasswordCalls, 1);
      expect(service.lastCurrentPassword, 'OldPass@1');
      expect(service.lastNewPassword, 'NewPass@2026');
      expect(find.text('Password updated successfully'), findsOneWidget);
    });

    testWidgets('change password failure surfaces errorMessage inline', (tester) async {
      final service = _SettingsStubAuthService(
        changePasswordError: ApiException(
          'Current password is incorrect',
          statusCode: 400,
        ),
      );
      final auth = AuthProvider(service);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_change_password_row')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('change_password_current_field')),
        'wrong_password',
      );
      await tester.enterText(
        find.byKey(const Key('change_password_new_field')),
        'NewPass@2026',
      );
      await tester.enterText(
        find.byKey(const Key('change_password_confirm_field')),
        'NewPass@2026',
      );

      await tester.ensureVisible(
        find.byKey(const Key('change_password_submit_button')),
      );
      await tester.tap(find.byKey(const Key('change_password_submit_button')));
      await tester.pumpAndSettle();

      expect(find.text('Current password is incorrect'), findsOneWidget);
    });

    testWidgets('Edit profile row pushes EditProfileScreen', (tester) async {
      final auth = AuthProvider(_SettingsStubAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapSettings(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settings_edit_profile_row')));
      await tester.pumpAndSettle();

      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('Log out triggers performLogout and returns to LoginScreen via AuthGate', (tester) async {
      final service = _SettingsStubAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider()..setGlucoseUnit('mmol/L');

      await tester.pumpWidget(
        _wrapSettings(
          auth: auth,
          settings: settings,
          home: const AuthGate(),
        ),
      );
      await tester.pumpAndSettle();

      // Push SettingsScreen on top of AuthGate (simulating Profile -> Settings).
      final navContext = tester.element(find.byType(AuthGate));
      Navigator.of(navContext).push(
        MaterialPageRoute<void>(builder: (_) => const SettingsScreen()),
      );
      await tester.pumpAndSettle();
      expect(find.byType(SettingsScreen), findsOneWidget);

      await tester.ensureVisible(
        find.byKey(const Key('settings_logout_button')),
      );
      await tester.tap(find.byKey(const Key('settings_logout_button')));
      await tester.pumpAndSettle();

      expect(service.logoutCalls, 1);
      expect(auth.isAuthenticated, isFalse);
      expect(settings.glucoseUnit, 'mg/dL');
      expect(find.byType(SettingsScreen), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('guards against missing providers without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const SettingsScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('mg/dL'), findsOneWidget);
      expect(find.text('English'), findsOneWidget);
    });
  });
}
