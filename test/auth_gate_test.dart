import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/routes/auth_gate.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/providers/dashboard_provider.dart';
import 'package:aims_diabetes/providers/password_reset_provider.dart';
import 'package:aims_diabetes/screens/authentication/login_screen.dart';
import 'package:aims_diabetes/screens/chat/chat_screen.dart';
import 'package:aims_diabetes/screens/dashboard/main_shell.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/services/mock_auth_service.dart';
import 'package:aims_diabetes/services/mock_dashboard_service.dart';
import 'package:aims_diabetes/services/mock_password_reset_service.dart';
import 'package:aims_diabetes/widgets/dashboard/quick_actions_row.dart';

class StubAuthService implements AuthService {
  StubAuthService({this.initialSession = false});

  final bool initialSession;
  bool session = false;
  int logoutCount = 0;

  @override
  Future<UserModel?> getCachedUser() async => null;

  @override
  Future<UserModel> getCurrentUser() async {
    return const UserModel(
      id: 1,
      name: 'Test Patient',
      email: 'patient@example.com',
    );
  }

  @override
  Future<bool> hasSession() async {
    session = initialSession;
    return session;
  }

  @override
  Future<UserModel> login({required String email, required String password}) async {
    session = true;
    return UserModel(id: 1, name: 'Test Patient', email: email);
  }

  @override
  Future<UserModel> register({required String name, required String email, required String password}) async {
    session = true;
    return UserModel(id: 2, name: name, email: email);
  }

  @override
  Future<void> logout() async {
    logoutCount++;
    session = false;
  }

  @override
  Future<void> refreshToken() async {}

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<void> changePassword({required String currentPassword, required String newPassword}) async {}

  @override
  Future<UserModel> updateProfile({
    String? name,
    String? email,
    int? age,
    String? gender,
    double? heightCm,
    double? weightKg,
    String? diabetesType,
  }) async {
    return UserModel(
      id: 1,
      name: name ?? 'Test Patient',
      email: email ?? 'patient@example.com',
      age: age,
      gender: gender,
      heightCm: heightCm,
      weightKg: weightKg,
      diabetesType: diabetesType,
    );
  }
}

Widget _wrapGate(
  AuthProvider authProvider, {
  DashboardProvider? dashboardProvider,
  PasswordResetProvider? passwordResetProvider,
  ThemeMode themeMode = ThemeMode.light,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<AuthProvider>.value(value: authProvider),
      ChangeNotifierProvider<DashboardProvider>.value(
        value: dashboardProvider ??
            DashboardProvider(MockDashboardService(simulatedDelay: Duration.zero)),
      ),
      if (passwordResetProvider != null)
        ChangeNotifierProvider<PasswordResetProvider>.value(
          value: passwordResetProvider,
        ),
    ],
    child: MaterialApp(
      theme: AppTheme.light,
      darkTheme: AppTheme.dark,
      themeMode: themeMode,
      home: const AuthGate(),
    ),
  );
}

void main() {
  group('AuthGate Routing & State Tests', () {
    testWidgets('Shows loading indicator while session is checking', (tester) async {
      final provider = AuthProvider(StubAuthService());
      expect(provider.isCheckingSession, isTrue);

      await tester.pumpWidget(_wrapGate(provider));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(MainShell), findsNothing);
    });

    testWidgets('Shows LoginScreen when user is unauthenticated', (tester) async {
      final provider = AuthProvider(StubAuthService(initialSession: false));
      await provider.initialize();
      expect(provider.isCheckingSession, isFalse);
      expect(provider.isAuthenticated, isFalse);

      await tester.pumpWidget(_wrapGate(provider));
      await tester.pumpAndSettle();

      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.text('Welcome Back'), findsOneWidget);
      expect(find.byType(MainShell), findsNothing);
    });

    testWidgets('Shows MainShell when user is authenticated', (tester) async {
      final mockService = MockAuthService();
      final provider = AuthProvider(mockService);
      await provider.login(email: 'sara@example.com', password: dummyUserPassword);
      expect(provider.isAuthenticated, isTrue);

      await tester.pumpWidget(_wrapGate(provider));
      await tester.pumpAndSettle();

      expect(find.byType(MainShell), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('SA'), findsOneWidget);
      expect(find.byKey(const Key('home_header_unread_badge')), findsOneWidget);
      expect(find.text('Blood Glucose'), findsOneWidget);
      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('Prediabetes Risk'), findsOneWidget);
      expect(
        find.text('Screening tool only — this is not a medical diagnosis.'),
        findsOneWidget,
      );
      expect(find.text('Home'), findsOneWidget);
      expect(find.text('Chat'), findsOneWidget);
      expect(find.text('Track'), findsOneWidget);
      expect(find.text('Profile'), findsOneWidget);
      expect(find.byKey(const Key('main_shell_fab')), findsOneWidget);
      expect(find.byType(LoginScreen), findsNothing);
    });

    testWidgets('Profile tab Log Out clears DashboardProvider and returns to LoginScreen', (tester) async {
      final stubService = StubAuthService(initialSession: true);
      final authProvider = AuthProvider(stubService);
      final dashboardProvider = DashboardProvider(
        MockDashboardService(simulatedDelay: Duration.zero),
      );
      await authProvider.login(email: 'patient@example.com', password: 'password');
      await dashboardProvider.loadDashboard();
      expect(authProvider.isAuthenticated, isTrue);
      expect(dashboardProvider.hasLoaded, isTrue);

      await tester.pumpWidget(
        _wrapGate(authProvider, dashboardProvider: dashboardProvider),
      );
      await tester.pumpAndSettle();
      expect(find.byType(MainShell), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('profile_logout_button')));
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();

      expect(stubService.logoutCount, 1);
      expect(authProvider.isAuthenticated, isFalse);
      expect(dashboardProvider.hasLoaded, isFalse);
      expect(dashboardProvider.data, isNull);
      expect(find.byType(MainShell), findsNothing);
      expect(find.byType(LoginScreen), findsOneWidget);
    });

    testWidgets('Profile tab Log Out resets PasswordResetProvider state', (tester) async {
      final stubService = StubAuthService(initialSession: true);
      final authProvider = AuthProvider(stubService);
      final passwordResetProvider = PasswordResetProvider(
        MockPasswordResetService(simulatedDelay: Duration.zero),
      );
      await authProvider.login(email: 'patient@example.com', password: 'password');
      await passwordResetProvider.requestOtp('patient@example.com');
      await passwordResetProvider.verifyOtp(
        passwordResetProvider.developmentOtpHint!,
      );
      expect(passwordResetProvider.email, 'patient@example.com');
      expect(passwordResetProvider.isOtpVerified, isTrue);

      await tester.pumpWidget(
        _wrapGate(authProvider, passwordResetProvider: passwordResetProvider),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('nav_tab_profile')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('profile_logout_button')));
      await tester.tap(find.byKey(const Key('profile_logout_button')));
      await tester.pumpAndSettle();

      expect(passwordResetProvider.email, isNull);
      expect(passwordResetProvider.isOtpVerified, isFalse);
      expect(passwordResetProvider.errorMessage, isNull);
      expect(authProvider.isAuthenticated, isFalse);
    });

    testWidgets('Tabs switch cleanly and center FAB opens quick-add sheet', (tester) async {
      final mockService = MockAuthService();
      final provider = AuthProvider(mockService);
      await provider.login(email: 'sara@example.com', password: dummyUserPassword);

      await tester.pumpWidget(_wrapGate(provider, themeMode: ThemeMode.dark));
      await tester.pumpAndSettle();

      // Switch through tabs
      await tester.tap(find.byKey(const Key('nav_tab_chat')));
      await tester.pumpAndSettle();
      expect(find.text('AI Assistant'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_track')));
      await tester.pumpAndSettle();
      expect(find.text('Health Tracking'), findsOneWidget);

      await tester.tap(find.byKey(const Key('nav_tab_home')));
      await tester.pumpAndSettle();
      expect(find.text('Sara'), findsOneWidget);

      // Open quick-add bottom sheet from center "+" FAB
      await tester.tap(find.byKey(const Key('main_shell_fab')));
      await tester.pumpAndSettle();
      expect(find.text('Quick Add'), findsOneWidget);
      expect(find.text('Log Blood Glucose'), findsOneWidget);
      expect(find.text('Log Meal'), findsOneWidget);
      expect(find.text('Log Water'), findsOneWidget);
      expect(find.text('Log Exercise'), findsOneWidget);
      expect(find.text('Log Medication'), findsOneWidget);
    });

    testWidgets('Tapping Ask AI quick action switches MainShell to Chat tab', (tester) async {
      final mockService = MockAuthService();
      final provider = AuthProvider(mockService);
      await provider.login(email: 'sara@example.com', password: dummyUserPassword);

      await tester.pumpWidget(_wrapGate(provider));
      await tester.pumpAndSettle();

      // Starts on Home tab (index 0)
      final stackBefore = tester.widget<IndexedStack>(find.byType(IndexedStack));
      expect(stackBefore.index, 0);

      await tester.ensureVisible(find.text('Ask AI'));
      await tester.tap(find.text('Ask AI'));
      await tester.pumpAndSettle();

      // Switches to Chat tab (index 1) without pushing a standalone route
      final stackAfter = tester.widget<IndexedStack>(find.byType(IndexedStack));
      expect(stackAfter.index, 1);
      expect(find.byType(ChatScreen), findsOneWidget);
      expect(find.text('AI Assistant'), findsOneWidget);
      expect(find.text('Ask AI — Coming soon'), findsNothing);
    });

    testWidgets('Ask AI is a safe no-op when QuickActionsRow renders outside MainShellScope', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const Scaffold(
            body: Padding(
              padding: EdgeInsets.all(16),
              child: QuickActionsRow(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Ask AI'));
      await tester.pumpAndSettle();

      expect(find.byType(QuickActionsRow), findsOneWidget);
      expect(find.text('Ask AI — Coming soon'), findsNothing);
    });

    testWidgets('Logging in from LoginScreen automatically routes to MainShell', (tester) async {
      final mockService = MockAuthService();
      final provider = AuthProvider(mockService);
      await provider.initialize();
      expect(provider.isAuthenticated, isFalse);

      await tester.pumpWidget(_wrapGate(provider));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);

      // Perform simulated login
      await tester.enterText(find.byKey(const Key('login_email_field')), 'sara@example.com');
      await tester.enterText(find.byKey(const Key('login_password_field')), dummyUserPassword);

      await tester.ensureVisible(find.byKey(const Key('login_submit_button')));
      await tester.tap(find.byKey(const Key('login_submit_button')));
      await tester.pumpAndSettle();

      expect(provider.isAuthenticated, isTrue);
      expect(find.byType(LoginScreen), findsNothing);
      expect(find.byType(MainShell), findsOneWidget);
      expect(find.text('Sara'), findsOneWidget);
      expect(find.text('SA'), findsOneWidget);
      expect(find.byKey(const Key('home_header_unread_badge')), findsOneWidget);
      expect(find.text('Blood Glucose'), findsOneWidget);
      expect(find.text('Reminders'), findsOneWidget);
      expect(find.text('Prediabetes Risk'), findsOneWidget);
      expect(
        find.text('Screening tool only — this is not a medical diagnosis.'),
        findsOneWidget,
      );
    });
  });
}
