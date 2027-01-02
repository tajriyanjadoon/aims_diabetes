import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';

import 'package:aims_diabetes/core/dummy_data/dummy_user.dart';
import 'package:aims_diabetes/core/network/api_exception.dart';
import 'package:aims_diabetes/core/theme/app_theme.dart';
import 'package:aims_diabetes/core/utils/profile_enum_mapper.dart';
import 'package:aims_diabetes/models/user_model.dart';
import 'package:aims_diabetes/providers/auth_provider.dart';
import 'package:aims_diabetes/screens/profile/edit_profile_screen.dart';
import 'package:aims_diabetes/services/auth_service.dart';
import 'package:aims_diabetes/widgets/common/primary_button.dart';

class _RecordingAuthService implements AuthService {
  _RecordingAuthService({
    UserModel? initialUser,
    this.errorToThrow,
    this.pendingCompleter,
  }) : _user = initialUser ?? dummyUser;

  UserModel _user;
  Exception? errorToThrow;
  Completer<UserModel>? pendingCompleter;

  int updateCalls = 0;
  String? lastName;
  String? lastEmail;
  int? lastAge;
  String? lastGender;
  double? lastHeightCm;
  double? lastWeightKg;
  String? lastDiabetesType;

  @override
  Future<UserModel?> getCachedUser() async => null;

  @override
  Future<UserModel> getCurrentUser() async => _user;

  @override
  Future<bool> hasSession() async => true;

  @override
  Future<UserModel> login({
    required String email,
    required String password,
  }) async =>
      _user;

  @override
  Future<UserModel> register({
    required String name,
    required String email,
    required String password,
  }) async =>
      _user;

  @override
  Future<void> logout() async {}

  @override
  Future<void> refreshToken() async {}

  @override
  Future<void> forgotPassword(String email) async {}

  @override
  Future<void> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {}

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
    updateCalls++;
    lastName = name;
    lastEmail = email;
    lastAge = age;
    lastGender = gender;
    lastHeightCm = heightCm;
    lastWeightKg = weightKg;
    lastDiabetesType = diabetesType;

    if (pendingCompleter != null) {
      return pendingCompleter!.future;
    }
    if (errorToThrow != null) {
      throw errorToThrow!;
    }
    _user = _user.copyWith(
      name: name,
      email: email,
      age: age,
      gender: gender,
      heightCm: heightCm,
      weightKg: weightKg,
      diabetesType: diabetesType,
    );
    return _user;
  }
}

Widget _wrapWithProvider(AuthProvider authProvider, {Widget? home}) {
  return ChangeNotifierProvider<AuthProvider>.value(
    value: authProvider,
    child: MaterialApp(
      theme: AppTheme.light,
      home: home ?? const EditProfileScreen(),
    ),
  );
}

void main() {
  group('EditProfileScreen widget tests', () {
    testWidgets('renders prefilled fields from current user and decorative camera badge', (tester) async {
      final service = _RecordingAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('SA'), findsOneWidget);
      expect(find.text('Sara Ahmed'), findsOneWidget);
      expect(find.text('sara@example.com'), findsOneWidget);
      expect(find.text('32'), findsOneWidget);
      expect(find.text('Female'), findsOneWidget);
      expect(find.text('165'), findsOneWidget);
      expect(find.text('68'), findsOneWidget);
      expect(find.text('Type 2'), findsOneWidget);
      expect(find.byKey(const Key('edit_profile_camera_badge')), findsOneWidget);

      // Camera badge is decorative only — tapping it must not show any SnackBar.
      await tester.tap(find.byKey(const Key('edit_profile_camera_badge')));
      await tester.pumpAndSettle();
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgets('editing fields and tapping Save changes calls updateProfile and pops', (tester) async {
      final service = _RecordingAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      bool? poppedResult;
      await tester.pumpWidget(
        _wrapWithProvider(
          auth,
          home: Builder(
            builder: (context) => Scaffold(
              body: ElevatedButton(
                onPressed: () async {
                  poppedResult = await Navigator.of(context).push<bool>(
                    MaterialPageRoute(
                      builder: (_) => const EditProfileScreen(),
                    ),
                  );
                },
                child: const Text('Open Edit'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Edit'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('edit_profile_name_field')),
        'Ayesha Khan',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_email_field')),
        'ayesha@example.com',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_age_field')),
        '40',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_height_field')),
        '170',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_weight_field')),
        '65',
      );

      // Pick Gender -> Other
      await tester.ensureVisible(
        find.byKey(const Key('edit_profile_gender_field')),
      );
      await tester.tap(find.byKey(const Key('edit_profile_gender_field')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Other'));
      await tester.pumpAndSettle();

      // Pick Diabetes type -> Prediabetes
      await tester.ensureVisible(
        find.byKey(const Key('edit_profile_diabetes_type_field')),
      );
      await tester.tap(
        find.byKey(const Key('edit_profile_diabetes_type_field')),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Prediabetes'));
      await tester.pumpAndSettle();

      // Save changes
      await tester.tap(find.byKey(const Key('edit_profile_save_button')));
      await tester.pumpAndSettle();

      expect(service.updateCalls, 1);
      expect(service.lastName, 'Ayesha Khan');
      expect(service.lastEmail, 'ayesha@example.com');
      expect(service.lastAge, 40);
      expect(service.lastGender, 'Other');
      expect(service.lastHeightCm, 170.0);
      expect(service.lastWeightKg, 65.0);
      expect(service.lastDiabetesType, 'Prediabetes');
      expect(poppedResult, isTrue);
      expect(find.byType(EditProfileScreen), findsNothing);
    });

    testWidgets('invalid input blocks save and shows validation errors', (tester) async {
      final service = _RecordingAuthService();
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('edit_profile_name_field')),
        '',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_email_field')),
        'invalid-email',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_age_field')),
        '200',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_height_field')),
        '20',
      );
      await tester.enterText(
        find.byKey(const Key('edit_profile_weight_field')),
        '500',
      );

      await tester.tap(find.byKey(const Key('edit_profile_save_button')));
      await tester.pumpAndSettle();

      expect(service.updateCalls, 0);
      expect(find.text('Please enter your full name'), findsOneWidget);
      expect(find.text('Please enter a valid email address'), findsOneWidget);
      expect(find.text('Age must be between 1 and 120'), findsOneWidget);
      expect(find.text('Height must be between 50 and 250 cm'), findsOneWidget);
      expect(find.text('Weight must be between 10 and 400 kg'), findsOneWidget);
    });

    testWidgets('isSaving disables both Save actions until request completes', (tester) async {
      final completer = Completer<UserModel>();
      final service = _RecordingAuthService(pendingCompleter: completer);
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('edit_profile_save_button')));
      await tester.pump();

      expect(auth.isSaving, isTrue);
      expect(service.updateCalls, 1);

      final appBarSave = tester.widget<TextButton>(
        find.byKey(const Key('edit_profile_appbar_save_button')),
      );
      expect(appBarSave.onPressed, isNull);

      final bottomSave = tester.widget<PrimaryButton>(
        find.byKey(const Key('edit_profile_save_button')),
      );
      expect(bottomSave.isLoading, isTrue);
      expect(bottomSave.onPressed, isNull);

      // Tapping app bar Save while saving does not trigger a duplicate call.
      await tester.tap(find.byKey(const Key('edit_profile_appbar_save_button')));
      await tester.pump();
      expect(service.updateCalls, 1);

      completer.complete(dummyUser);
      await tester.pumpAndSettle();
      expect(auth.isSaving, isFalse);
    });

    testWidgets('service failure surfaces errorMessage in SnackBar', (tester) async {
      final service = _RecordingAuthService(
        errorToThrow: ApiException('Profile update failed', statusCode: 500),
      );
      final auth = AuthProvider(service);
      await auth.login(email: dummyUser.email, password: dummyUserPassword);

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('edit_profile_save_button')));
      await tester.pumpAndSettle();

      expect(find.text('Profile update failed'), findsOneWidget);
      expect(find.byType(EditProfileScreen), findsOneWidget);
    });

    testWidgets('maps backend slugs (female, type1) to display labels and highlights them in pickers', (tester) async {
      final backendSlugUser = dummyUser.copyWith(
        gender: 'female',
        diabetesType: 'type1',
      );
      final service = _RecordingAuthService(initialUser: backendSlugUser);
      final auth = AuthProvider(service);
      await auth.initialize();

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      expect(find.text('Female'), findsOneWidget);
      expect(find.text('Type 1'), findsOneWidget);
      expect(find.text('female'), findsNothing);
      expect(find.text('type1'), findsNothing);

      // Opening Gender picker highlights 'Female' as selected.
      await tester.ensureVisible(
        find.byKey(const Key('edit_profile_gender_field')),
      );
      await tester.tap(find.byKey(const Key('edit_profile_gender_field')));
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      await tester.tap(find.text('Female').last);
      await tester.pumpAndSettle();

      // Opening Diabetes type picker highlights 'Type 1' as selected.
      await tester.ensureVisible(
        find.byKey(const Key('edit_profile_diabetes_type_field')),
      );
      await tester.tap(
        find.byKey(const Key('edit_profile_diabetes_type_field')),
      );
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
      expect(find.text('None'), findsOneWidget);
      await tester.tap(find.text('Type 1').last);
      await tester.pumpAndSettle();

      // Verify ProfileEnumMapper constants back the picker options.
      expect(EditProfileScreen.genderOptions, ProfileEnumMapper.genderOptions);
      expect(
        EditProfileScreen.diabetesTypeOptions,
        ProfileEnumMapper.diabetesTypeOptions,
      );
    });

    testWidgets('handles null and unknown backend gender/diabetesType safely without crashing', (tester) async {
      const userWithUnknowns = UserModel(
        id: 9,
        name: 'Alex Test',
        email: 'alex@example.com',
        gender: null,
        diabetesType: 'legacy_custom',
      );
      final service = _RecordingAuthService(initialUser: userWithUnknowns);
      final auth = AuthProvider(service);
      await auth.initialize();

      await tester.pumpWidget(_wrapWithProvider(auth));
      await tester.pumpAndSettle();

      expect(find.text('Select'), findsOneWidget);
      expect(find.text('legacy_custom'), findsOneWidget);
    });

    testWidgets('guards against missing AuthProvider without throwing', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: const EditProfileScreen(),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('?'), findsOneWidget);
    });
  });
}
