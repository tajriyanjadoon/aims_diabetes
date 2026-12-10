import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/logout_helper.dart';
import '../../core/utils/validators.dart';
import '../../providers/auth_provider.dart';
import '../../providers/settings_provider.dart';
import '../../widgets/common/app_text_field.dart';
import '../../widgets/common/danger_outlined_button.dart';
import '../../widgets/common/primary_button.dart';
import 'edit_profile_screen.dart';

/// Settings screen matching Figma `15 · Settings` (node `54:290`).
///
/// Organizes Account, Preferences, Notifications, Support, and Logout actions.
/// Preferences and notification toggles bind live to [SettingsProvider], while
/// Change Password wires to [AuthProvider.changePassword] and Logout delegates
/// to [performLogout].
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const List<String> glucoseUnitOptions = <String>['mg/dL', 'mmol/L'];
  static const List<String> languageOptions = <String>['English', 'Urdu'];

  SettingsProvider? _watchSettings(BuildContext context) {
    try {
      return context.watch<SettingsProvider>();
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

  Future<void> _openChoiceSheet({
    required BuildContext context,
    required String title,
    required List<String> options,
    required String selected,
    required ValueChanged<String> onSelected,
  }) async {
    final picked = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        final colors = sheetContext.appColors;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetDragHandle(),
                const SizedBox(height: AppSpacing.md),
                Text(
                  title,
                  style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.sm),
                for (var i = 0; i < options.length; i++) ...[
                  if (i > 0)
                    Divider(
                      height: 1,
                      thickness: 1,
                      color: colors.borderSubtle,
                    ),
                  InkWell(
                    onTap: () => Navigator.of(sheetContext).pop(options[i]),
                    borderRadius: BorderRadius.circular(AppRadius.sm),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: AppSpacing.md,
                        horizontal: AppSpacing.xs,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              options[i],
                              style: (options[i] == selected
                                      ? AppTextStyles.labelStrong
                                      : AppTextStyles.bodyDefault)
                                  .copyWith(
                                color: options[i] == selected
                                    ? colors.textBrand
                                    : colors.textPrimary,
                              ),
                            ),
                          ),
                          if (options[i] == selected)
                            Icon(
                              Icons.check_rounded,
                              size: 20,
                              color: colors.textBrand,
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );

    if (picked != null) {
      onSelected(picked);
    }
  }

  Future<void> _openChangePasswordSheet(BuildContext context) async {
    final succeeded = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (_) => const _ChangePasswordSheet(),
    );

    if (succeeded == true && context.mounted) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text('Password updated successfully'),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  Future<void> _openInfoSheet({
    required BuildContext context,
    required String title,
    required String body,
    required IconData icon,
    required Color iconBg,
    required Color iconColor,
  }) async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: context.appColors.bgSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        final colors = sheetContext.appColors;
        return SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const _SheetDragHandle(),
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: iconBg,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      alignment: Alignment.center,
                      child: Icon(icon, size: 20, color: iconColor),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        title,
                        style: AppTextStyles.h3.copyWith(
                          color: colors.textPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  body,
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                PrimaryButton(
                  text: 'Got it',
                  onPressed: () => Navigator.of(sheetContext).pop(),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Future<void> _handleLogout(BuildContext context) async {
    try {
      await performLogout(context);
    } on ProviderNotFoundException catch (_) {
      return;
    }
    if (context.mounted) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final settings = _watchSettings(context);
    final isAuthLoading = _watchAuthLoading(context);

    final glucoseUnit =
        settings?.glucoseUnit ?? SettingsProvider.defaultGlucoseUnit;
    final language = settings?.language ?? SettingsProvider.defaultLanguage;
    final medicationReminders = settings?.medicationReminders ??
        SettingsProvider.defaultMedicationReminders;
    final glucoseAlerts =
        settings?.glucoseAlerts ?? SettingsProvider.defaultGlucoseAlerts;
    final waterReminders =
        settings?.waterReminders ?? SettingsProvider.defaultWaterReminders;

    return Scaffold(
      backgroundColor: colors.bgApp,
      body: SafeArea(
        child: Column(
          children: [
            _SettingsAppBar(
              onBack: () => Navigator.of(context).maybePop(),
            ),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.xs,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // ── ACCOUNT ─────────────────────────────────────────────
                    const _SectionHeader('ACCOUNT'),
                    const SizedBox(height: AppSpacing.sm),
                    _SettingsGroupCard(
                      children: [
                        _SettingsActionRow(
                          key: const Key('settings_edit_profile_row'),
                          icon: Icons.person_outline_rounded,
                          iconBg: colors.bgPrimarySubtle,
                          iconColor: colors.textBrand,
                          label: 'Edit profile',
                          onTap: () {
                            Navigator.of(context).push(
                              MaterialPageRoute<void>(
                                builder: (_) => const EditProfileScreen(),
                              ),
                            );
                          },
                        ),
                        const _RowDivider(),
                        _SettingsActionRow(
                          key: const Key('settings_change_password_row'),
                          icon: Icons.shield_outlined,
                          iconBg: colors.successSubtle,
                          iconColor: colors.successText,
                          label: 'Change password',
                          onTap: () => _openChangePasswordSheet(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── PREFERENCES ─────────────────────────────────────────
                    const _SectionHeader('PREFERENCES'),
                    const SizedBox(height: AppSpacing.sm),
                    _SettingsGroupCard(
                      children: [
                        _SettingsActionRow(
                          key: const Key('settings_glucose_units_row'),
                          icon: Icons.water_drop_outlined,
                          iconBg: colors.infoSubtle,
                          iconColor: colors.infoText,
                          label: 'Glucose units',
                          trailingValue: glucoseUnit,
                          onTap: () => _openChoiceSheet(
                            context: context,
                            title: 'Glucose units',
                            options: glucoseUnitOptions,
                            selected: glucoseUnit,
                            onSelected: (unit) =>
                                settings?.setGlucoseUnit(unit),
                          ),
                        ),
                        const _RowDivider(),
                        _SettingsActionRow(
                          key: const Key('settings_language_row'),
                          icon: Icons.chat_bubble_outline_rounded,
                          iconBg: colors.bgPrimarySubtle,
                          iconColor: colors.textBrand,
                          label: 'Language',
                          trailingValue: language,
                          onTap: () => _openChoiceSheet(
                            context: context,
                            title: 'Language',
                            options: languageOptions,
                            selected: language,
                            onSelected: (lang) => settings?.setLanguage(lang),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── NOTIFICATIONS ───────────────────────────────────────
                    const _SectionHeader('NOTIFICATIONS'),
                    const SizedBox(height: AppSpacing.sm),
                    _SettingsGroupCard(
                      children: [
                        _SettingsSwitchRow(
                          switchKey: const Key(
                            'settings_medication_reminders_switch',
                          ),
                          icon: Icons.medication_outlined,
                          iconBg: colors.warningSubtle,
                          iconColor: colors.warningText,
                          label: 'Medication reminders',
                          value: medicationReminders,
                          onChanged: (v) =>
                              settings?.setMedicationReminders(v),
                        ),
                        const _RowDivider(),
                        _SettingsSwitchRow(
                          switchKey: const Key(
                            'settings_glucose_alerts_switch',
                          ),
                          icon: Icons.water_drop_outlined,
                          iconBg: colors.infoSubtle,
                          iconColor: colors.infoText,
                          label: 'Glucose alerts',
                          value: glucoseAlerts,
                          onChanged: (v) => settings?.setGlucoseAlerts(v),
                        ),
                        const _RowDivider(),
                        _SettingsSwitchRow(
                          switchKey: const Key(
                            'settings_water_reminders_switch',
                          ),
                          icon: Icons.notifications_none_rounded,
                          iconBg: colors.bgPrimarySubtle,
                          iconColor: colors.textBrand,
                          label: 'Water reminders',
                          value: waterReminders,
                          onChanged: (v) => settings?.setWaterReminders(v),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.md),

                    // ── SUPPORT ─────────────────────────────────────────────
                    const _SectionHeader('SUPPORT'),
                    const SizedBox(height: AppSpacing.sm),
                    _SettingsGroupCard(
                      children: [
                        _SettingsActionRow(
                          key: const Key('settings_help_support_row'),
                          icon: Icons.chat_bubble_outline_rounded,
                          iconBg: colors.bgPrimarySubtle,
                          iconColor: colors.textBrand,
                          label: 'Help & support',
                          onTap: () => _openInfoSheet(
                            context: context,
                            title: 'Help & support',
                            body:
                                'AIMS-Diabetes helps you log daily blood glucose, '
                                'meals, water intake, exercise, and medications '
                                'in one place.\n\n'
                                'This preview build runs offline with sample data '
                                'for demonstration purposes and is not intended '
                                'to replace professional medical advice.',
                            icon: Icons.chat_bubble_outline_rounded,
                            iconBg: colors.bgPrimarySubtle,
                            iconColor: colors.textBrand,
                          ),
                        ),
                        const _RowDivider(),
                        _SettingsActionRow(
                          key: const Key('settings_privacy_data_row'),
                          icon: Icons.shield_outlined,
                          iconBg: colors.successSubtle,
                          iconColor: colors.successText,
                          label: 'Privacy & data',
                          onTap: () => _openInfoSheet(
                            context: context,
                            title: 'Privacy & data',
                            body:
                                'In this version of AIMS-Diabetes, all profile '
                                'details, health logs, and preferences are stored '
                                'locally in memory using mock data.\n\n'
                                'No personal health information is transmitted to '
                                'external servers, and logging out clears your '
                                'active session state.',
                            icon: Icons.shield_outlined,
                            iconBg: colors.successSubtle,
                            iconColor: colors.successText,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.lg),

                    // ── LOG OUT ─────────────────────────────────────────────
                    DangerOutlinedButton(
                      key: const Key('settings_logout_button'),
                      text: 'Log out',
                      isLoading: isAuthLoading,
                      onPressed: () => _handleLogout(context),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsAppBar extends StatelessWidget {
  const _SettingsAppBar({required this.onBack});

  final VoidCallback onBack;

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
              key: const Key('settings_back_button'),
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
              'Settings',
              textAlign: TextAlign.center,
              style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
            ),
          ),
          const SizedBox(width: 42, height: 42),
        ],
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader(this.title);

  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    return Text(
      title,
      style: AppTextStyles.overline.copyWith(color: colors.textTertiary),
    );
  }
}

class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Container(
      decoration: BoxDecoration(
        color: colors.bgSurface,
        borderRadius: BorderRadius.circular(AppRadius.xl),
        boxShadow: [
          BoxShadow(
            color: colors.textPrimary.withValues(alpha: 0.06),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md - 2,
        vertical: AppSpacing.xxs,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: children,
      ),
    );
  }
}

class _RowDivider extends StatelessWidget {
  const _RowDivider();

  @override
  Widget build(BuildContext context) {
    return Divider(
      height: 1,
      thickness: 1,
      color: context.appColors.borderSubtle,
    );
  }
}

class _SettingsActionRow extends StatelessWidget {
  const _SettingsActionRow({
    super.key,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.onTap,
    this.trailingValue,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final String? trailingValue;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: iconBg,
                borderRadius: BorderRadius.circular(AppRadius.sm - 1),
              ),
              alignment: Alignment.center,
              child: Icon(icon, size: 19, color: iconColor),
            ),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                label,
                style: AppTextStyles.labelStrong.copyWith(
                  color: colors.textPrimary,
                ),
              ),
            ),
            if (trailingValue != null) ...[
              Text(
                trailingValue!,
                style: AppTextStyles.bodyDefault.copyWith(
                  color: colors.textTertiary,
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
            ],
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: colors.textTertiary,
            ),
          ],
        ),
      ),
    );
  }
}

class _SettingsSwitchRow extends StatelessWidget {
  const _SettingsSwitchRow({
    required this.switchKey,
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
      child: Row(
        children: [
          Container(
            width: 36,
            height: 36,
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(AppRadius.sm - 1),
            ),
            alignment: Alignment.center,
            child: Icon(icon, size: 19, color: iconColor),
          ),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              label,
              style: AppTextStyles.labelStrong.copyWith(
                color: colors.textPrimary,
              ),
            ),
          ),
          Switch.adaptive(
            key: switchKey,
            value: value,
            onChanged: onChanged,
            activeTrackColor: colors.bgPrimary,
            activeThumbColor: colors.textOnPrimary,
          ),
        ],
      ),
    );
  }
}

class _SheetDragHandle extends StatelessWidget {
  const _SheetDragHandle();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: 40,
        height: 4,
        decoration: BoxDecoration(
          color: context.appColors.borderDefault,
          borderRadius: BorderRadius.circular(AppRadius.full),
        ),
      ),
    );
  }
}

class _ChangePasswordSheet extends StatefulWidget {
  const _ChangePasswordSheet();

  @override
  State<_ChangePasswordSheet> createState() => _ChangePasswordSheetState();
}

class _ChangePasswordSheetState extends State<_ChangePasswordSheet> {
  final _formKey = GlobalKey<FormState>();
  final _currentController = TextEditingController();
  final _newController = TextEditingController();
  final _confirmController = TextEditingController();
  String? _submitError;

  @override
  void dispose() {
    _currentController.dispose();
    _newController.dispose();
    _confirmController.dispose();
    super.dispose();
  }

  bool _watchLoading(BuildContext context) {
    try {
      return context.select<AuthProvider, bool>((p) => p.isLoading);
    } on ProviderNotFoundException catch (_) {
      return false;
    }
  }

  Future<void> _submit() async {
    AuthProvider? auth;
    try {
      auth = context.read<AuthProvider>();
    } on ProviderNotFoundException catch (_) {
      return;
    }

    if (auth.isLoading) return;
    FocusScope.of(context).unfocus();

    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() => _submitError = null);

    final ok = await auth.changePassword(
      currentPassword: _currentController.text,
      newPassword: _newController.text,
    );

    if (!mounted) return;

    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _submitError = auth?.errorMessage ??
            'Unable to update password. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final isLoading = _watchLoading(context);
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.lg + keyboardInset,
        ),
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _SheetDragHandle(),
              const SizedBox(height: AppSpacing.md),
              Text(
                'Change password',
                style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const Key('change_password_current_field'),
                label: 'Current password',
                hintText: 'Enter current password',
                controller: _currentController,
                isPassword: true,
                enabled: !isLoading,
                textInputAction: TextInputAction.next,
                validator: AppValidators.loginPassword,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const Key('change_password_new_field'),
                label: 'New password',
                hintText: 'Enter new password',
                helperText: AppValidators.passwordRequirementsText,
                controller: _newController,
                isPassword: true,
                enabled: !isLoading,
                textInputAction: TextInputAction.next,
                validator: AppValidators.newPassword,
              ),
              const SizedBox(height: AppSpacing.md),
              AppTextField(
                key: const Key('change_password_confirm_field'),
                label: 'Confirm new password',
                hintText: 'Re-enter new password',
                controller: _confirmController,
                isPassword: true,
                enabled: !isLoading,
                textInputAction: TextInputAction.done,
                validator: (v) =>
                    AppValidators.confirmPassword(v, _newController.text),
              ),
              if (_submitError != null) ...[
                const SizedBox(height: AppSpacing.sm),
                Text(
                  _submitError!,
                  key: const Key('change_password_error_text'),
                  style: AppTextStyles.captionStrong.copyWith(
                    color: colors.dangerText,
                  ),
                ),
              ],
              const SizedBox(height: AppSpacing.lg),
              PrimaryButton(
                key: const Key('change_password_submit_button'),
                text: 'Update password',
                isLoading: isLoading,
                onPressed: isLoading ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
