import 'package:flutter/material.dart';

import '../../models/dashboard_model.dart';
import '../../providers/meal_provider.dart';
import '../../providers/medication_provider.dart';
import '../../screens/meals/meal_screen.dart';
import '../../screens/medication/medication_screen.dart';
import '../../screens/water/water_screen.dart';
import '../../widgets/medication/medication_dose_tile.dart';

/// Pure helper that merges live pending medication doses (from
/// [MedicationProvider]) and a live `"Log your lunch"` reminder (shown only
/// when [MealProvider] has no `'Lunch'` logged today) with the remaining
/// reminders from [DashboardProvider].
///
/// Reused by both `HomeScreen` and `RemindersScreen` so both views stay
/// identical without duplicating merge logic.
List<DashboardReminder> buildMergedReminders({
  required List<DashboardReminder> dashboardReminders,
  MedicationProvider? medicationProvider,
  MealProvider? mealProvider,
}) {
  final result = <DashboardReminder>[];

  // 1) Medication reminders (live when MedicationProvider is present).
  if (medicationProvider != null) {
    result.addAll(
      medicationProvider.pendingDoses
          .where((dose) => dose.remindersEnabled)
          .map(
            (dose) => DashboardReminder(
              id: 'med_dose_${dose.id}',
              title: '${dose.medicationName} ${dose.dosage}'.trim(),
              subtitle: (dose.notes != null && dose.notes!.trim().isNotEmpty)
                  ? dose.notes!.trim()
                  : 'Scheduled dose',
              timeLabel:
                  MedicationDoseTile.formatScheduledTime(dose.scheduledAt),
              category: 'medication',
              isCompleted: false,
            ),
          ),
    );
  } else {
    result.addAll(
      dashboardReminders.where((r) {
        final cat = r.category.trim().toLowerCase();
        return cat == 'medication' || cat == 'med' || cat == 'pill';
      }),
    );
  }

  // 2) Remaining non-medication, non-meal reminders (e.g. water).
  result.addAll(
    dashboardReminders.where((r) {
      final cat = r.category.trim().toLowerCase();
      return cat != 'medication' &&
          cat != 'med' &&
          cat != 'pill' &&
          cat != 'meal' &&
          cat != 'food';
    }),
  );

  // 3) Meal reminder: live when MealProvider is present (shown only while
  //    no Lunch is logged today); falls back to DashboardProvider otherwise.
  if (mealProvider != null) {
    if (!mealProvider.hasMealType('Lunch')) {
      result.add(
        const DashboardReminder(
          id: 'meal_lunch',
          title: 'Log your lunch',
          subtitle: 'Meal tracking',
          timeLabel: '2:00 PM',
          category: 'meal',
          isCompleted: false,
        ),
      );
    }
  } else {
    result.addAll(
      dashboardReminders.where((r) {
        final cat = r.category.trim().toLowerCase();
        return cat == 'meal' || cat == 'food';
      }),
    );
  }

  return result;
}

/// Navigates to the tracking screen associated with [reminder]'s category.
///
/// Shared by `HomeScreen` and `RemindersScreen`.
void openReminderDestination(BuildContext context, DashboardReminder reminder) {
  final cat = reminder.category.trim().toLowerCase();
  if (cat == 'meal' || cat == 'food') {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MealScreen(),
      ),
    );
  } else if (cat == 'medication' || cat == 'med' || cat == 'pill') {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const MedicationScreen(),
      ),
    );
  } else if (cat == 'water' || cat == 'hydration') {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const WaterScreen(),
      ),
    );
  }
}
