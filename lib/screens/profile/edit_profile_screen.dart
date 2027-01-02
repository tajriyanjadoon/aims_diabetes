import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/profile_enum_mapper.dart';
import '../../core/utils/validators.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/primary_button.dart';
import '../../widgets/profile/profile_picker_field.dart';

/// Edit Profile screen matching Figma `14 · Edit Profile` (node `53:330`).
///
/// Prefills fields from [AuthProvider.currentUser], validates inputs via
/// [AppValidators], and persists edits through [AuthProvider.updateProfile].
class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  static const List<String> genderOptions = ProfileEnumMapper.genderOptions;

  static const List<String> diabetesTypeOptions =
      ProfileEnumMapper.diabetesTypeOptions;

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _ageController = TextEditingController();
  final _heightController = TextEditingController();
  final _weightController = TextEditingController();

  String? _selectedGender;
  String? _selectedDiabetesType;

  @override
  void initState() {
    super.initState();
    final user = _readCurrentUser();
    if (user != null) {
      _nameController.text = user.name;
      _emailController.text = user.email;
      if (user.age != null) {
        _ageController.text = user.age.toString();
      }
      if (user.heightCm != null) {
        _heightController.text = _formatNumber(user.heightCm!);
      }
      if (user.weightKg != null) {
        _weightController.text = _formatNumber(user.weightKg!);
      }
      _selectedGender = ProfileEnumMapper.genderToDisplay(user.gender);
      _selectedDiabetesType =
          ProfileEnumMapper.diabetesTypeToDisplay(user.diabetesType);
    }
    _nameController.addListener(_onNameChanged);
  }

  @override
  void dispose() {
    _nameController.removeListener(_onNameChanged);
    _nameController.dispose();
    _emailController.dispose();
    _ageController.dispose();
    _heightController.dispose();
    _weightController.dispose();
    super.dispose();
  }

  void _onNameChanged() {
    if (mounted) setState(() {});
  }

  UserModel? _readCurrentUser() {
    try {
      return context.read<AuthProvider>().currentUser;
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  bool _watchIsSaving(BuildContext context) {
    try {
      return context.select<AuthProvider, bool>((p) => p.isSaving);
    } on ProviderNotFoundException catch (_) {
      return false;
    }
  }

  static String _formatNumber(double value) {
    return value == value.roundToDouble()
        ? value.toInt().toString()
        : value.toString();
  }

  static String _initialsFor(String rawName) {
    final parts = rawName
        .trim()
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return '?';
    if (parts.length == 1) {
      return parts.first.substring(0, 1).toUpperCase();
    }
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _handleSave() async {
    AuthProvider? provider;
    try {
      provider = context.read<AuthProvider>();
    } on ProviderNotFoundException catch (_) {
      return;
    }

    if (provider.isSaving) return;

    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    final ageText = _ageController.text.trim();
    final heightText = _heightController.text.trim();
    final weightText = _weightController.text.trim();

    final ok = await provider.updateProfile(
      name: _nameController.text.trim(),
      email: _emailController.text.trim(),
      age: ageText.isEmpty ? null : int.parse(ageText),
      gender: _selectedGender,
      heightCm: heightText.isEmpty ? null : double.parse(heightText),
      weightKg: weightText.isEmpty ? null : double.parse(weightText),
      diabetesType: _selectedDiabetesType,
    );

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      final message =
          provider.errorMessage ?? 'Unable to update profile. Please try again.';
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(message),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isSaving = _watchIsSaving(context);
    final initials = _initialsFor(_nameController.text);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            _EditProfileAppBar(
              isSaving: isSaving,
              onBack: () => Navigator.of(context).maybePop(),
              onSave: _handleSave,
            ),
            Expanded(
              child: SingleChildScrollView(
                keyboardDismissBehavior:
                    ScrollViewKeyboardDismissBehavior.onDrag,
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.xl,
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // ── Avatar with decorative camera badge ───────────────
                      Center(
                        child: _ProfileAvatarHeader(initials: initials),
                      ),
                      const SizedBox(height: AppSpacing.lg),

                      // ── Full name ─────────────────────────────────────────
                      AppTextField(
                        key: const Key('edit_profile_name_field'),
                        label: 'Full name',
                        hintText: 'Enter your full name',
                        controller: _nameController,
                        validator: AppValidators.fullName,
                        textInputAction: TextInputAction.next,
                        enabled: !isSaving,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Email ─────────────────────────────────────────────
                      AppTextField(
                        key: const Key('edit_profile_email_field'),
                        label: 'Email',
                        hintText: 'Enter your email',
                        controller: _emailController,
                        validator: AppValidators.email,
                        keyboardType: TextInputType.emailAddress,
                        textInputAction: TextInputAction.next,
                        enabled: !isSaving,
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Age | Gender ──────────────────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              key: const Key('edit_profile_age_field'),
                              label: 'Age',
                              hintText: 'Years',
                              controller: _ageController,
                              validator: AppValidators.profileAge,
                              keyboardType: TextInputType.number,
                              textInputAction: TextInputAction.next,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.digitsOnly,
                                LengthLimitingTextInputFormatter(3),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: ProfilePickerField(
                              fieldKey: const Key('edit_profile_gender_field'),
                              label: 'Gender',
                              sheetTitle: 'Select gender',
                              options: EditProfileScreen.genderOptions,
                              selectedValue: _selectedGender,
                              placeholder: 'Select',
                              enabled: !isSaving,
                              onChanged: (value) {
                                setState(() => _selectedGender = value);
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Height (cm) | Weight (kg) ─────────────────────────
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: AppTextField(
                              key: const Key('edit_profile_height_field'),
                              label: 'Height (cm)',
                              hintText: 'e.g. 165',
                              controller: _heightController,
                              validator: AppValidators.profileHeightCm,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              textInputAction: TextInputAction.next,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,1}$'),
                                ),
                                LengthLimitingTextInputFormatter(6),
                              ],
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppTextField(
                              key: const Key('edit_profile_weight_field'),
                              label: 'Weight (kg)',
                              hintText: 'e.g. 68',
                              controller: _weightController,
                              validator: AppValidators.profileWeightKg,
                              keyboardType: const TextInputType.numberWithOptions(
                                decimal: true,
                              ),
                              textInputAction: TextInputAction.done,
                              enabled: !isSaving,
                              inputFormatters: [
                                FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d*\.?\d{0,1}$'),
                                ),
                                LengthLimitingTextInputFormatter(6),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.md),

                      // ── Diabetes type ─────────────────────────────────────
                      ProfilePickerField(
                        fieldKey:
                            const Key('edit_profile_diabetes_type_field'),
                        label: 'Diabetes type',
                        sheetTitle: 'Select diabetes type',
                        options: EditProfileScreen.diabetesTypeOptions,
                        selectedValue: _selectedDiabetesType,
                        placeholder: 'Select diabetes type',
                        enabled: !isSaving,
                        onChanged: (value) {
                          setState(() => _selectedDiabetesType = value);
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ── Sticky bottom action bar ────────────────────────────────────
            _StickySaveProfileBar(
              isSaving: isSaving,
              onSavePressed: _handleSave,
            ),
          ],
        ),
      ),
    );
  }
}

class _EditProfileAppBar extends StatelessWidget {
  const _EditProfileAppBar({
    required this.isSaving,
    required this.onBack,
    required this.onSave,
  });

  final bool isSaving;
  final VoidCallback onBack;
  final VoidCallback onSave;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        AppSpacing.sm,
      ),
      child: Row(
        children: [
          Material(
            color: colors.bgSurface,
            borderRadius: BorderRadius.circular(AppRadius.sm),
            child: InkWell(
              key: const Key('edit_profile_back_button'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              child: Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                  boxShadow: [
                    BoxShadow(
                      color: colors.textPrimary.withValues(alpha: 0.06),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 24,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ),
          Expanded(
            child: Text(
              'Edit Profile',
              textAlign: TextAlign.center,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          TextButton(
            key: const Key('edit_profile_appbar_save_button'),
            onPressed: isSaving ? null : onSave,
            style: TextButton.styleFrom(
              minimumSize: const Size(42, 42),
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
              foregroundColor: colors.textBrand,
              disabledForegroundColor: colors.textTertiary,
            ),
            child: Text(
              'Save',
              style: AppTextStyles.labelButton.copyWith(
                color: isSaving ? colors.textTertiary : colors.textBrand,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileAvatarHeader extends StatelessWidget {
  const _ProfileAvatarHeader({required this.initials});

  final String initials;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: SizedBox(
        width: 96,
        height: 96,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Container(
              width: 96,
              height: 96,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                  colors: [
                    AppColors.purple600,
                    AppColors.purple400,
                  ],
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                initials,
                style: AppTextStyles.h1.copyWith(color: colors.textOnPrimary),
              ),
            ),
            // Decorative camera badge overlay (photo upload is out of scope).
            Positioned(
              right: -2,
              bottom: -2,
              child: Container(
                key: const Key('edit_profile_camera_badge'),
                width: 32,
                height: 32,
                decoration: BoxDecoration(
                  color: colors.bgSurface,
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: colors.bgApp,
                    width: 3,
                  ),
                ),
                alignment: Alignment.center,
                child: Icon(
                  Icons.camera_alt_outlined,
                  size: 16,
                  color: colors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StickySaveProfileBar extends StatelessWidget {
  const _StickySaveProfileBar({
    required this.isSaving,
    required this.onSavePressed,
  });

  final bool isSaving;
  final VoidCallback onSavePressed;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final bottomInset = MediaQuery.viewPaddingOf(context).bottom;

    return Container(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.lg,
        AppSpacing.sm,
        AppSpacing.lg,
        bottomInset > 0 ? bottomInset : AppSpacing.lg,
      ),
      decoration: BoxDecoration(
        color: colors.bgSurface,
        border: Border(
          top: BorderSide(color: colors.borderSubtle),
        ),
      ),
      child: PrimaryButton(
        key: const Key('edit_profile_save_button'),
        text: 'Save changes',
        isLoading: isSaving,
        onPressed: isSaving ? null : onSavePressed,
      ),
    );
  }
}
