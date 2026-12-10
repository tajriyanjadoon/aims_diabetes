/// Pre-populated dummy JSON for the Exercise Tracking module.
///
/// Uses the exact snake_case keys expected from `GET /api/v1/health-logs/exercise`
/// and is parsed through `ExerciseLog.fromJson` inside `MockExerciseService`.
///
/// Dataset tuning (anchored relative to today inside `MockExerciseService`):
/// - Today (day 0): Walk (30 min, 230 kcal, Moderate) + Yoga (12 min, 90 kcal, Low)
///   → 42 min active, 320 kcal burned, 2 logs, 42/60 = 70% (goalMet = false).
/// - Yesterday (day -1): Cycle (25 min, 195 kcal, Moderate).
/// - Prior week (days -2 to -6): Run 35 min, rest day 0 min, Gym 45 min,
///   Walk 20 min + Yoga 15 min (null calories), Swim 30 min.
/// - 7-day weeklySeries (oldest → newest): [30, 35, 45, 0, 35, 25, 42] = 212 min.
const List<Map<String, dynamic>> dummyExerciseJson = [
  // ── Today (day 0): 42 min, 320 kcal ───────────────────────────────────────
  {
    'id': 8,
    'user_id': 'mock_user_1',
    'activity': 'Yoga',
    'duration_min': 12,
    'calories': 90,
    'intensity': 'Low',
    'performed_at': '2026-12-01T18:00:00Z',
  },
  {
    'id': 7,
    'user_id': 'mock_user_1',
    'activity': 'Walk',
    'duration_min': 30,
    'calories': 230,
    'intensity': 'Moderate',
    'performed_at': '2026-12-01T07:00:00Z',
  },

  // ── Yesterday (day -1): 25 min ────────────────────────────────────────────
  {
    'id': 6,
    'user_id': 'mock_user_1',
    'activity': 'Cycle',
    'duration_min': 25,
    'calories': 195,
    'intensity': 'Moderate',
    'performed_at': '2026-11-30T17:30:00Z',
  },

  // ── Day -2: 35 min ────────────────────────────────────────────────────────
  {
    'id': 5,
    'user_id': 'mock_user_1',
    'activity': 'Run',
    'duration_min': 35,
    'calories': 340,
    'intensity': 'High',
    'performed_at': '2026-11-29T08:00:00Z',
  },

  // ── Day -3 (2026-11-28): 0 min (rest day) ─────────────────────────────────

  // ── Day -4: 45 min ────────────────────────────────────────────────────────
  {
    'id': 4,
    'user_id': 'mock_user_1',
    'activity': 'Gym',
    'duration_min': 45,
    'calories': 310,
    'intensity': 'High',
    'performed_at': '2026-11-27T18:15:00Z',
  },

  // ── Day -5: 35 min (includes null calories entry) ─────────────────────────
  {
    'id': 3,
    'user_id': 'mock_user_1',
    'activity': 'Yoga',
    'duration_min': 15,
    'calories': null,
    'intensity': 'Low',
    'performed_at': '2026-11-26T19:00:00Z',
  },
  {
    'id': 2,
    'user_id': 'mock_user_1',
    'activity': 'Walk',
    'duration_min': 20,
    'calories': 130,
    'intensity': 'Low',
    'performed_at': '2026-11-26T07:30:00Z',
  },

  // ── Day -6: 30 min ────────────────────────────────────────────────────────
  {
    'id': 1,
    'user_id': 'mock_user_1',
    'activity': 'Swim',
    'duration_min': 30,
    'calories': 270,
    'intensity': 'Moderate',
    'performed_at': '2026-11-25T08:30:00Z',
  },
];
