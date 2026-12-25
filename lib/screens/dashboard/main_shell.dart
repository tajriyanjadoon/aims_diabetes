import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../chat/chat_screen.dart';
import '../exercise/log_workout_screen.dart';
import '../glucose/add_glucose_reading_screen.dart';
import '../meals/add_meal_screen.dart';
import '../medication/medication_screen.dart';
import '../profile/profile_screen.dart';
import '../track/track_screen.dart';
import '../water/add_water_screen.dart';
import 'home_screen.dart';

/// Inherited scope exposing [MainShell]'s tab switching to descendant widgets
/// (for example, Home's quick actions switching to the root Chat tab).
class MainShellScope extends InheritedWidget {
  const MainShellScope({
    super.key,
    required this.selectedIndex,
    required this.selectTab,
    required super.child,
  });

  /// Currently active bottom navigation tab index
  /// (`0` Home, `1` Chat, `2` Track, `3` Profile).
  final int selectedIndex;

  /// Switches [MainShell] to the tab at [index].
  final void Function(int index) selectTab;

  /// Returns the nearest [MainShellScope], or `null` when rendered outside
  /// [MainShell] (such as in isolated widget tests).
  static MainShellScope? of(BuildContext context) {
    return context.getInheritedWidgetOfExactType<MainShellScope>();
  }

  @override
  bool updateShouldNotify(MainShellScope oldWidget) =>
      selectedIndex != oldWidget.selectedIndex;
}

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
    ChatScreen(),
    TrackScreen(),
    ProfileScreen(),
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
    final keyboardOpen = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: colors.bgApp,
      extendBody: true,
      body: MainShellScope(
        selectedIndex: _selectedIndex,
        selectTab: _onTabSelected,
        child: IndexedStack(
          index: _selectedIndex,
          children: _tabs,
        ),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      floatingActionButton: keyboardOpen
          ? null
          : FloatingActionButton(
              key: const Key('main_shell_fab'),
              onPressed: () => _showQuickAddSheet(context),
              tooltip: 'Quick Add',
              backgroundColor: colors.bgPrimary,
              foregroundColor: colors.textOnPrimary,
              elevation: 6,
              shape: const CircleBorder(),
              child: const Icon(Icons.add_rounded, size: 28),
            ),
      bottomNavigationBar: keyboardOpen
          ? null
          : BottomAppBar(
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
