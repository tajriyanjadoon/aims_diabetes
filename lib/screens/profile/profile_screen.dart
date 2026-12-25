import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/logout_helper.dart';
import '../../models/user_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common/danger_outlined_button.dart';
import '../../widgets/profile/health_profile_card.dart';
import '../../widgets/profile/profile_header_card.dart';
import '../../widgets/profile/profile_settings_card.dart';
import 'edit_profile_screen.dart';
import 'settings_screen.dart';

/// Profile root tab screen matching Figma `05 · Profile` (node `26:100`).
///
/// Displays the user's gradient identity header, health profile summary with
/// semantic BMI pill, quick-links to [SettingsScreen], and the `"Log out"`
/// action wired to [performLogout].
class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  UserModel? _watchUser(BuildContext context) {
    try {
      return context.select<AuthProvider, UserModel?>((p) => p.currentUser);
    } on ProviderNotFoundException catch (_) {
      return null;
    }
  }

  bool _watchAuthLoading(BuildContext context) {
    try {
      return context.select<AuthProvider, bool>((p) => p.isLoading);
    } on ProviderNotFoundException catch (_) {
      return false;
    }
  }

  String _watchGlucoseUnit(BuildContext context) {
    try {
      return context.select<SettingsProvider, String>((p) => p.glucoseUnit);
    } on ProviderNotFoundException catch (_) {
      return SettingsProvider.defaultGlucoseUnit;
    }
  }

  void _openEditProfile(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const EditProfileScreen(),
      ),
    );
  }

  void _openSettings(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => const SettingsScreen(),
      ),
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    try {
      await performLogout(context);
    } on ProviderNotFoundException catch (_) {
      // Allows isolated widget tests without AuthProvider to tap safely.
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final user = _watchUser(context);
    final isAuthLoading = _watchAuthLoading(context);
    final glucoseUnit = _watchGlucoseUnit(context);

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg,
            AppSpacing.sm,
            AppSpacing.lg,
            AppSpacing.xxxl + AppSpacing.lg,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // ── Root Tab Title ──────────────────────────────────────────
              Padding(
                padding: const EdgeInsets.only(
                  top: AppSpacing.xxs,
                  bottom: AppSpacing.xxs,
                ),
                child: Text(
                  'Profile',
                  style: AppTextStyles.h1.copyWith(color: colors.textPrimary),
                ),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Profile Header Card ─────────────────────────────────────
              ProfileHeaderCard(
                name: user?.name ?? '',
                email: user?.email ?? '',
                onEditTap: () => _openEditProfile(context),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Health Profile Card ─────────────────────────────────────
              HealthProfileCard(
                user: user,
                onEditTap: () => _openEditProfile(context),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Settings Quick-Links Card ───────────────────────────────
              ProfileSettingsCard(
                glucoseUnit: glucoseUnit,
                onOpenSettings: () => _openSettings(context),
              ),
              const SizedBox(height: AppSpacing.md),

              // ── Log Out Action ──────────────────────────────────────────
              DangerOutlinedButton(
                key: const Key('profile_logout_button'),
                text: 'Log out',
                isLoading: isAuthLoading,
                onPressed: () => _handleLogout(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
