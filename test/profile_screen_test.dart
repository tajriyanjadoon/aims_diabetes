import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/routes/auth_gate.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/settings_provider.dart';
import 'package:aims_diabetes/screens/authentication/login_screen.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/screens/profile/edit_profile_screen.dart';
import 'package:aims_diabetes/screens/profile/profile_screen.dart';
import 'package:aims_diabetes/screens/profile/settings_screen.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/widgets/common/status_pill.dart';
import 'package:aims_diabetes/widgets/profile/health_profile_card.dart';

Widget _wrapProfile({
  required AuthProvider auth,
  SettingsProvider? settings,
  Widget? home,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: auth),
      if (settings != null)
        ChangeNotifierProvider<SettingsProvider>.value(value: settings),
      ChangeNotifierProvider<DashboardProvider>(
        create: (_) => DashboardProvider(
          MockDashboardService(simulatedDelay: Duration.zero),
        ),
      ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      home: home ?? const ProfileScreen(),
    ),
  );
}

void main() {
  group('ProfileScreen widget tests', () {
    testWidgets('renders populated user header, 5 health rows, and semantic BMI pill', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapProfile(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      expect(find.text('Profile'), findsOneWidget);
      expect(find.text('SA'), findsOneWidget);
      expect(find.text('Sara Ahmed'), findsOneWidget);
      expect(find.text('sara@example.com'), findsOneWidget);

      expect(find.text('32 years'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('165 cm'), findsOneWidget);
      expect(find.text('68 kg'), findsOneWidget);
      expect(find.text('25.0'), findsOneWidget);

      final pill = tester.widget<StatusPill>(
        find.byKey(const Key('profile_bmi_pill')),
      );
      expect(pill.label, 'Overweight');
      expect(pill.type, StatusPillType.warning);

      // Verify semantic category mapping helper for all WHO categories.
      expect(HealthProfileCard.bmiPillTypeFor('Normal'), StatusPillType.success);
      expect(HealthProfileCard.bmiPillTypeFor('Overweight'), StatusPillType.warning);
      expect(HealthProfileCard.bmiPillTypeFor('Obese'), StatusPillType.danger);
      expect(HealthProfileCard.bmiPillTypeFor('Underweight'), StatusPillType.info);
    });

    testWidgets('Measurement units row reflects SettingsProvider.glucoseUnit live', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapProfile(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      expect(find.text('Measurement units (mg/dL)'), findsOneWidget);

      settings.setGlucoseUnit('mmol/L');
      await tester.pumpAndSettle();

      expect(find.text('Measurement units (mmol/L)'), findsOneWidget);
    });

    testWidgets('newly-registered user with nullable fields renders em-dashes without crashing', (tester) async {
      final service = MockAuthService();
      final auth = AuthProvider(service);
      await service.register(
        name: 'New Patient',
        email: 'new@example.com',
        password: 'NewUser@2026',
      );
      await auth.login(email: 'new@example.com', password: 'NewUser@2026');

      await tester.pumpWidget(_wrapProfile(auth: auth));
      await tester.pumpAndSettle();

      expect(find.text('NP'), findsOneWidget);
      expect(find.text('New Patient'), findsOneWidget);
      expect(find.text('new@example.com'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(5));
      expect(find.byKey(const Key('profile_bmi_pill')), findsNothing);
      // Graceful fallback when SettingsProvider is absent.
      expect(find.text('Measurement units (mg/dL)'), findsOneWidget);
    });

    testWidgets('both Edit affordances push EditProfileScreen and edits reflect live', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapProfile(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      // 1. Header Edit pill -> EditProfileScreen -> back
      await tester.tap(find.byKey(const Key('profile_header_edit_button')));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);
      await tester.tap(find.byKey(const Key('edit_profile_back_button')));
      await tester.pumpAndSettle();
      expect(find.byType(ProfileScreen), findsOneWidget);

      // 2. Health profile Edit link -> edit height/weight -> save -> BMI updates live
      await tester.tap(find.byKey(const Key('profile_health_edit_button')));
      await tester.pumpAndSettle();
      expect(find.byType(EditProfileScreen), findsOneWidget);

      await tester.enterText(
        find.byKey(const Key('edit_profile_height_field')),
        '170',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_weight_field')),
        '65',
      );
      await tester.tap(find.byKey(const Key('edit_profile_save_button')));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('170 cm'), findsOneWidget);
      expect(find.text('65 kg'), findsOneWidget);
      expect(find.text('22.5'), findsOneWidget);

      final pill = tester.widget<StatusPill>(
        find.byKey(const Key('profile_bmi_pill')),
      );
      expect(pill.label, 'Normal');
      expect(pill.type, StatusPillType.success);
    });

    testWidgets('all 4 settings rows push SettingsScreen', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider();

      await tester.pumpWidget(_wrapProfile(auth: auth, settings: settings));
      await tester.pumpAndSettle();

      const rowKeys = <Key>[
        Key('profile_settings_reminders_row'),
        Key('profile_settings_units_row'),
        Key('profile_settings_privacy_row'),
        Key('profile_settings_help_row'),
      ];

      for (final key in rowKeys) {
        await tester.ensureVisible(find.byKey(key));
        await tester.tap(find.byKey(key));
        await tester.pumpAndSettle();
        expect(find.byType(SettingsScreen), findsOneWidget);

        await tester.tap(find.byKey(const Key('settings_back_button')));
        await tester.pumpAndSettle();
        expect(find.byType(ProfileScreen), findsOneWidget);
      }
    });

    testWidgets('MainShell Profile tab renders ProfileScreen and Log out returns to LoginScreen', (tester) async {
      final auth = AuthProvider(MockAuthService());
      await auth.login(email: dummyUser.email, password: dummyUserPassword);
      final settings = SettingsProvider()..setGlucoseUnit('mmol/L');

      await tester.pumpWidget(
        _wrapProfile(
          auth: auth,
          settings: settings,
          home: const AuthGate(),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MainShell), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();

      expect(find.byType(ProfileScreen), findsOneWidget);
      expect(find.text('Profile — coming soon'), findsNothing);
      expect(find.text('Measurement units (mmol/L)'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('profile_logout_button')));
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();

      expect(auth.isAuthenticated, isFalse);
      expect(settings.glucoseUnit, 'mg/dL');
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('HealthProfileCard displays mapped gender label when user stores backend slug', (tester) async {
      const backendSlugUser = UserModel(
        id: 5,
        name: 'Hina Khan',
        email: 'hina@example.com',
        age: 28,
        gender: 'female',
        diabetesType: 'type1',
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: HealthProfileCard(
              user: backendSlugUser,
              onEditTap: () {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Female'), findsOneWidget);
      expect(find.text('female'), findsNothing);
    });

    testWidgets('guards against missing providers without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const ProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Profile'), findsNWidgets(2));
      expect(find.text('Measurement units (mg/dL)'), findsOneWidget);
      expect(find.text('—'), findsNWidgets(5));
    });
  });
}
