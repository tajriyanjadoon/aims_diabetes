/// Pre-populated dummy JSON for the Home Dashboard module.
///
/// Values mirror the Figma `Home Dashboard` (`8:5`) and `DARK · Home` (`80:298`)
/// reference frames so the UI can be developed and tested completely offline.
///
/// All Dashboard dummy data is centralized in this file and parsed through
/// `DashboardData.fromJson` inside `MockDashboardService`.
///
/// All timestamps (`recorded_at`, `assessed_at`, `synced_at`) are generated
/// relative to [now] (defaulting to `DateTime.now()`) and are never in the
/// future.
Map<String, dynamic> dummyDashboardJson({DateTime? now}) {
  final anchor = (now ?? DateTime.now()).toUtc();
  final recordedAt = anchor.subtract(const Duration(minutes: 5));
  final assessedAt = anchor.subtract(const Duration(days: 14));

  return {
    'glucose': {
      'glucose_value': 112.0,
      'unit': 'mg/dL',
      'measurement_type': 'Fasting',
      'status': 'In range',
      'trend_label': 'Stable vs. yesterday',
      'recorded_at': recordedAt.toIso8601String(),
      'sparkline_points': [118.0, 108.0, 124.0, 106.0, 121.0, 109.0, 112.0],
    },
    'water': {
      'consumed_liters': 1.2,
      'goal_liters': 2.0,
    },
    'exercise': {
      'active_minutes': 42,
      'goal_minutes': 60,
    },
    'medication': {
      'taken_doses': 1,
      'total_doses': 2,
    },
    'reminders': [
      {
        'id': 'rem_1',
        'title': 'Metformin 500 mg',
        'subtitle': 'After breakfast',
        'time_label': '1:00 PM',
        'category': 'medication',
        'is_completed': false,
      },
      {
        'id': 'rem_2',
        'title': 'Drink a glass of water',
        'subtitle': 'Hydration reminder',
        'time_label': 'Now',
        'category': 'water',
        'is_completed': false,
      },
      {
        'id': 'rem_3',
        'title': 'Log your lunch',
        'subtitle': 'Meal tracking',
        'time_label': '2:00 PM',
        'category': 'meal',
        'is_completed': false,
      },
    ],
    'risk': {
      'risk_level': 'Low Risk',
      'assessment_name': 'CDC Risk Test',
      'updated_label': 'updated 2 weeks ago',
      'score': 3,
      'max_score': 11,
      'assessed_at': assessedAt.toIso8601String(),
    },
    'unread_notifications': 1,
    'synced_at': anchor.toIso8601String(),
  };
}
