import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/theme/app_theme.dart';
import '../../providers/auth_provider.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/exercise_provider.dart';
import '../../providers/glucose_provider.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../providers/water_provider.dart';
import '../../widgets/common/primary_button.dart';
import '../exercise/log_workout_screen.dart';
import '../glucose/add_glucose_reading_screen.dart';
import '../meals/add_meal_screen.dart';
import '../medication/medication_screen.dart';
import '../water/add_water_screen.dart';
import 'home_screen.dart';

/// Authenticated application shell for AIMS-Diabetes.
///
/// Hosts the 4 primary tabs (`Home`, `Chat`, `Track`, `Profile`) inside an
/// [IndexedStack] so each tab preserves its state across switches, paired with
/// a notched [BottomAppBar] and a centered brand-purple `+` [FloatingActionButton]
/// matching Figma component `Bottom Nav` (node `9:106`).
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _selectedIndex = 0;

  static const List<Widget> _tabs = <Widget>[
    HomeScreen(),
    _ChatPlaceholderTab(),
    _TrackPlaceholderTab(),
    _ProfilePlaceholderTab(),
  ];

  void _onTabSelected(int index) {
    if (_selectedIndex == index) return;
    setState(() => _selectedIndex = index);
  }

  void _showQuickAddSheet(BuildContext context) {
    final colors = context.appColors;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: colors.bgSurface,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppRadius.xl),
        ),
      ),
      builder: (sheetContext) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.sm,
              AppSpacing.lg,
              AppSpacing.lg,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: AppSpacing.xxxl,
                    height: AppSpacing.xxs,
                    decoration: BoxDecoration(
                      color: colors.borderDefault,
                      borderRadius: BorderRadius.circular(AppRadius.full),
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Text(
                  'Quick Add',
                  style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                ),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  'Choose an entry to log',
                  style: AppTextStyles.captionDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                _QuickAddTile(
                  icon: Icons.water_drop_outlined,
                  iconBg: colors.infoSubtle,
                  iconColor: colors.infoText,
                  label: 'Log Blood Glucose',
                  onTap: () => _handleQuickAddTap(sheetContext, 'Log Blood Glucose'),
                ),
                _QuickAddTile(
                  icon: Icons.restaurant_outlined,
                  iconBg: colors.successSubtle,
                  iconColor: colors.successText,
                  label: 'Log Meal',
                  onTap: () => _handleQuickAddTap(sheetContext, 'Log Meal'),
                ),
                _QuickAddTile(
                  icon: Icons.local_drink_outlined,
                  iconBg: colors.bgPrimarySubtle,
                  iconColor: colors.textBrand,
                  label: 'Log Water',
                  onTap: () => _handleQuickAddTap(sheetContext, 'Log Water'),
                ),
                _QuickAddTile(
                  icon: Icons.monitor_heart_outlined,
                  iconBg: colors.warningSubtle,
                  iconColor: colors.warningText,
                  label: 'Log Exercise',
                  onTap: () => _handleQuickAddTap(sheetContext, 'Log Exercise'),
                ),
                _QuickAddTile(
                  icon: Icons.medication_outlined,
                  iconBg: colors.bgPrimarySubtle,
                  iconColor: colors.textBrand,
                  label: 'Log Medication',
                  onTap: () =>
                      _handleQuickAddTap(sheetContext, 'Log Medication'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _handleQuickAddTap(BuildContext sheetContext, String label) {
    Navigator.of(sheetContext).pop();
    if (label == 'Log Blood Glucose') {
      // Pops with the "Reading added" SnackBar on save. Home GlucoseCard
      // watches GlucoseProvider directly and updates immediately.
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const AddGlucoseReadingScreen(),
        ),
      );
      return;
    }
    if (label == 'Log Water') {
      // Pops with the "Water added" SnackBar on save. Home Water summary tile
      // watches WaterProvider directly and updates immediately.
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const AddWaterScreen(),
        ),
      );
      return;
    }
    if (label == 'Log Exercise') {
      // Pops with the "Workout added" SnackBar on save. Home Exercise summary
      // tile watches ExerciseProvider directly and updates immediately.
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const LogWorkoutScreen(),
        ),
      );
      return;
    }
    if (label == 'Log Meal') {
      // Pops with the "Meal added" SnackBar on save. Home Reminders watches
      // MealProvider directly and clears the Lunch reminder once logged.
      Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (_) => const AddMealScreen(),
        ),
      );
      return;
    }
    if (label == 'Log Medication') {
      Navigator.of(context).push<void>(
        MaterialPageRoute<void>(
          builder: (_) => const MedicationScreen(),
        ),
      );
      return;
    }

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('$label — Coming soon'),
          behavior: SnackBarBehavior.floating,
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return Scaffold(
      backgroundColor: colors.bgApp,
      extendBody: true,
      body: IndexedStack(
        index: _selectedIndex,
        children: _tabs,
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: FloatingActionButton(
        key: const Key('main_shell_fab'),
        onPressed: () => _showQuickAddSheet(context),
        tooltip: 'Quick Add',
        backgroundColor: colors.bgPrimary,
        foregroundColor: colors.textOnPrimary,
        elevation: 6,
        shape: const CircleBorder(),
        child: const Icon(Icons.add_rounded, size: 28),
      ),
      bottomNavigationBar: BottomAppBar(
        color: colors.bgSurface,
        surfaceTintColor: Colors.transparent,
        elevation: 8,
        shape: const CircularNotchedRectangle(),
        notchMargin: AppSpacing.xs,
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.xs),
        height: 68,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceAround,
          children: [
            _NavTabItem(
              key: const Key('nav_tab_home'),
              icon: Icons.home_outlined,
              activeIcon: Icons.home_rounded,
              label: 'Home',
              isSelected: _selectedIndex == 0,
              onTap: () => _onTabSelected(0),
            ),
            _NavTabItem(
              key: const Key('nav_tab_chat'),
              icon: Icons.chat_bubble_outline_rounded,
              activeIcon: Icons.chat_bubble_rounded,
              label: 'Chat',
              isSelected: _selectedIndex == 1,
              onTap: () => _onTabSelected(1),
            ),
            const SizedBox(width: AppSpacing.xxxl + AppSpacing.md),
            _NavTabItem(
              key: const Key('nav_tab_track'),
              icon: Icons.monitor_heart_outlined,
              activeIcon: Icons.monitor_heart_rounded,
              label: 'Track',
              isSelected: _selectedIndex == 2,
              onTap: () => _onTabSelected(2),
            ),
            _NavTabItem(
              key: const Key('nav_tab_profile'),
              icon: Icons.person_outline_rounded,
              activeIcon: Icons.person_rounded,
              label: 'Profile',
              isSelected: _selectedIndex == 3,
              onTap: () => _onTabSelected(3),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavTabItem extends StatelessWidget {
  const _NavTabItem({
    super.key,
    required this.icon,
    required this.activeIcon,
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final IconData icon;
  final IconData activeIcon;
  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final itemColor = isSelected ? colors.textBrand : colors.textTertiary;

    return Expanded(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                isSelected ? activeIcon : icon,
                size: 24,
                color: itemColor,
              ),
              const SizedBox(height: AppSpacing.xxs),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.overline.copyWith(
                  color: itemColor,
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                  letterSpacing: 0,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickAddTile extends StatelessWidget {
  const _QuickAddTile({
    required this.icon,
    required this.iconBg,
    required this.iconColor,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final Color iconBg;
  final Color iconColor;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: AppSpacing.xxs),
      leading: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: iconBg,
          borderRadius: BorderRadius.circular(AppRadius.sm),
        ),
        child: Icon(icon, color: iconColor, size: 22),
      ),
      title: Text(
        label,
        style: AppTextStyles.labelStrong.copyWith(color: colors.textPrimary),
      ),
      trailing: Icon(
        Icons.chevron_right_rounded,
        color: colors.textTertiary,
      ),
      onTap: onTap,
    );
  }
}

class _ChatPlaceholderTab extends StatelessWidget {
  const _ChatPlaceholderTab();

  @override
  Widget build(BuildContext context) {
    return const _SimplePlaceholderTab(
      icon: Icons.chat_bubble_outline_rounded,
      title: 'Chat — coming soon',
    );
  }
}

class _TrackPlaceholderTab extends StatelessWidget {
  const _TrackPlaceholderTab();

  @override
  Widget build(BuildContext context) {
    return const _SimplePlaceholderTab(
      icon: Icons.monitor_heart_outlined,
      title: 'Track — coming soon',
    );
  }
}

class _SimplePlaceholderTab extends StatelessWidget {
  const _SimplePlaceholderTab({
    required this.icon,
    required this.title,
  });

  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.bgPrimarySubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: colors.textBrand, size: 30),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                title,
                style: AppTextStyles.h3.copyWith(color: colors.textPrimary),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProfilePlaceholderTab extends StatelessWidget {
  const _ProfilePlaceholderTab();

  void _handleLogout(BuildContext context) {
    try {
      context.read<DashboardProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without DashboardProvider.
    }
    try {
      context.read<GlucoseProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without GlucoseProvider.
    }
    try {
      context.read<WaterProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without WaterProvider.
    }
    try {
      context.read<ExerciseProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without ExerciseProvider.
    }
    try {
      context.read<MedicationProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without MedicationProvider.
    }
    try {
      context.read<MealProvider>().clear();
    } on ProviderNotFoundException catch (_) {
      // Allows isolated AuthGate widget tests to run without MealProvider.
    }
    context.read<AuthProvider>().logout();
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.appColors;
    final auth = context.watch<AuthProvider>();
    final user = auth.currentUser;

    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64,
                height: 64,
                decoration: BoxDecoration(
                  color: colors.bgPrimarySubtle,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.person_outline_rounded,
                  color: colors.textBrand,
                  size: 30,
                ),
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                user?.name ?? 'Profile',
                style: AppTextStyles.h2.copyWith(color: colors.textPrimary),
                textAlign: TextAlign.center,
              ),
              if (user?.email != null && user!.email.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.xxs),
                Text(
                  user.email,
                  style: AppTextStyles.bodyDefault.copyWith(
                    color: colors.textSecondary,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Profile — coming soon',
                style: AppTextStyles.captionDefault.copyWith(
                  color: colors.textTertiary,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: AppSpacing.xl),
              PrimaryButton(
                key: const Key('profile_logout_button'),
                text: 'Log Out',
                isLoading: auth.isLoading,
                onPressed: () => _handleLogout(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
