/// Pre-populated dummy JSON for today's Water Tracking module.
///
/// Uses the exact snake_case keys expected from `GET /api/v1/health-logs/water`
/// and is parsed through `WaterLog.fromJson` inside `MockWaterService`.
///
/// Dataset tuning (matching Figma `09 · Water Intake`, node `52:146`):
/// - 4 logs: 250 + 500 + 250 + 200 = 1,200 mL
/// - Daily goal: 2,000 mL (2.0 L)
/// - Progress: 60% (1.2 / 2.0 L)
/// - Note: `MockWaterService` anchors these seed entries to today's local date
///   while preserving their time-of-day so "Today" scoping always reflects them.
const List<Map<String, dynamic>> dummyWaterJson = [
  {
    'id': 4,
    'user_id': 'mock_user_1',
    'amount_ml': 250,
    'recorded_at': '2026-11-30T10:15:00Z',
  },
  {
    'id': 3,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-30T09:00:00Z',
  },
  {
    'id': 2,
    'user_id': 'mock_user_1',
    'amount_ml': 250,
    'recorded_at': '2026-11-30T08:00:00Z',
  },
  {
    'id': 1,
    'user_id': 'mock_user_1',
    'amount_ml': 200,
    'recorded_at': '2026-11-30T07:15:00Z',
  },
];

/// Historical water intake logs for prior days (`day -1` through `day -6`,
/// anchored to `2026-11-30` inside `MockWaterService`).
///
/// Kept separate from [dummyWaterJson] so today's 4 Figma logs (`1,200 mL`)
/// remain untouched while Track's week strip can inspect past days.
const List<Map<String, dynamic>> dummyWaterHistoryJson = [
  // Day -1 (4 logs = 1,550 mL)
  {
    'id': 5,
    'user_id': 'mock_user_1',
    'amount_ml': 350,
    'recorded_at': '2026-11-29T18:30:00Z',
  },
  {
    'id': 6,
    'user_id': 'mock_user_1',
    'amount_ml': 400,
    'recorded_at': '2026-11-29T15:00:00Z',
  },
  {
    'id': 7,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-29T11:30:00Z',
  },
  {
    'id': 8,
    'user_id': 'mock_user_1',
    'amount_ml': 300,
    'recorded_at': '2026-11-29T08:15:00Z',
  },
  // Day -2 (3 logs = 1,500 mL)
  {
    'id': 9,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-28T17:45:00Z',
  },
  {
    'id': 10,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-28T13:00:00Z',
  },
  {
    'id': 11,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-28T08:30:00Z',
  },
  // Day -3 (3 logs = 1,250 mL)
  {
    'id': 12,
    'user_id': 'mock_user_1',
    'amount_ml': 400,
    'recorded_at': '2026-11-27T18:15:00Z',
  },
  {
    'id': 13,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-27T14:00:00Z',
  },
  {
    'id': 14,
    'user_id': 'mock_user_1',
    'amount_ml': 350,
    'recorded_at': '2026-11-27T09:00:00Z',
  },
  // Day -4 (3 logs = 1,250 mL)
  {
    'id': 15,
    'user_id': 'mock_user_1',
    'amount_ml': 350,
    'recorded_at': '2026-11-26T17:00:00Z',
  },
  {
    'id': 16,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-26T12:30:00Z',
  },
  {
    'id': 17,
    'user_id': 'mock_user_1',
    'amount_ml': 400,
    'recorded_at': '2026-11-26T08:00:00Z',
  },
  // Day -5 (3 logs = 1,400 mL)
  {
    'id': 18,
    'user_id': 'mock_user_1',
    'amount_ml': 400,
    'recorded_at': '2026-11-25T18:00:00Z',
  },
  {
    'id': 19,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-25T13:30:00Z',
  },
  {
    'id': 20,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-25T08:45:00Z',
  },
  // Day -6 (2 logs = 1,000 mL)
  {
    'id': 21,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-24T16:30:00Z',
  },
  {
    'id': 22,
    'user_id': 'mock_user_1',
    'amount_ml': 500,
    'recorded_at': '2026-11-24T09:15:00Z',
  },
];
