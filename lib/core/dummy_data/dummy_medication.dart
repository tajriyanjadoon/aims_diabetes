/// Pre-populated dummy JSON for the Medication Tracking module.
///
/// Mirrors Figma `10 · Medication` (node `52:239`):
/// - Regimens:
///   1. `Metformin` — `500 mg`, `Tablet`, `Twice daily` (`08:00`, `20:00`)
///   2. `Vitamin D` — `1000 IU`, `Capsule`, `Once daily` (`09:00`)
/// - Today's 3 scheduled doses (`2026-11-27`):
///   - `Metformin` `08:00` (taken)
///   - `Vitamin D` `09:00` (taken)
///   - `Metformin` `20:00` (pending)
///   -> Computed today = `2 / 3`.
/// - Prior 3 days (`2026-11-24`, `2026-11-25`, `2026-11-26`):
///   - 3 doses/day × 3 days = 9 doses, all taken.
///   -> Computed weekly = `11 / 12` (`92%`).
///
/// `MockMedicationService` parses these via `Medication.fromJson` /
/// `MedicationDose.fromJson` and shifts dose dates relative to the active
/// local day so "Today" and the 7-day weekly window always remain accurate
/// regardless of the calendar date.
const List<Map<String, dynamic>> dummyMedicationsJson = [
  {
    'id': 1,
    'user_id': 'mock_user_1',
    'name': 'Metformin',
    'dosage': '500 mg',
    'form': 'Tablet',
    'frequency': 'Twice daily',
    'times': ['08:00', '20:00'],
    'reminders_enabled': true,
    'notes': 'With meals',
  },
  {
    'id': 2,
    'user_id': 'mock_user_1',
    'name': 'Vitamin D',
    'dosage': '1000 IU',
    'form': 'Capsule',
    'frequency': 'Once daily',
    'times': ['09:00'],
    'reminders_enabled': true,
    'notes': 'With breakfast',
  },
];

const List<Map<String, dynamic>> dummyMedicationDosesJson = [
  // ── Today (anchor day: 2026-11-27) -> 2 taken / 3 total ───────────────────
  {
    'id': 101,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-27T08:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-27T08:05:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },
  {
    'id': 102,
    'medication_id': 2,
    'medication_name': 'Vitamin D',
    'dosage': '1000 IU',
    'scheduled_at': '2026-11-27T09:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-27T09:03:00Z',
    'reminders_enabled': true,
    'notes': 'With breakfast',
  },
  {
    'id': 103,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-27T20:00:00Z',
    'is_taken': false,
    'taken_at': null,
    'reminders_enabled': true,
    'notes': 'With meals',
  },

  // ── Day -1 (2026-11-26) -> 3 taken / 3 total ──────────────────────────────
  {
    'id': 104,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-26T08:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-26T08:04:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },
  {
    'id': 105,
    'medication_id': 2,
    'medication_name': 'Vitamin D',
    'dosage': '1000 IU',
    'scheduled_at': '2026-11-26T09:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-26T09:02:00Z',
    'reminders_enabled': true,
    'notes': 'With breakfast',
  },
  {
    'id': 106,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-26T20:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-26T20:06:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },

  // ── Day -2 (2026-11-25) -> 3 taken / 3 total ──────────────────────────────
  {
    'id': 107,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-25T08:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-25T08:03:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },
  {
    'id': 108,
    'medication_id': 2,
    'medication_name': 'Vitamin D',
    'dosage': '1000 IU',
    'scheduled_at': '2026-11-25T09:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-25T09:05:00Z',
    'reminders_enabled': true,
    'notes': 'With breakfast',
  },
  {
    'id': 109,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-25T20:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-25T20:01:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },

  // ── Day -3 (2026-11-24) -> 3 taken / 3 total ──────────────────────────────
  {
    'id': 110,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-24T08:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-24T08:07:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },
  {
    'id': 111,
    'medication_id': 2,
    'medication_name': 'Vitamin D',
    'dosage': '1000 IU',
    'scheduled_at': '2026-11-24T09:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-24T09:00:00Z',
    'reminders_enabled': true,
    'notes': 'With breakfast',
  },
  {
    'id': 112,
    'medication_id': 1,
    'medication_name': 'Metformin',
    'dosage': '500 mg',
    'scheduled_at': '2026-11-24T20:00:00Z',
    'is_taken': true,
    'taken_at': '2026-11-24T20:08:00Z',
    'reminders_enabled': true,
    'notes': 'With meals',
  },
];
