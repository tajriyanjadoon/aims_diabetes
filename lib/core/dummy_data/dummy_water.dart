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
