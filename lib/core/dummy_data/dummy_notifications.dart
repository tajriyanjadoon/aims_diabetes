/// Pre-populated dummy data for the Notifications module (Figma `16 · Notifications`,
/// node `54:388`).
///
/// All timestamps are computed relative to `now` (never fixed calendar dates),
/// with today's items clamped inside today's local calendar day and `<= now`
/// so early-morning runs never shift them into Yesterday or the future.
library;

/// Generates the 5 Figma notification entries relative to [now] (defaults to
/// `DateTime.now()`).
List<Map<String, dynamic>> dummyNotificationsJson({DateTime? now}) {
  final localNow = (now ?? DateTime.now()).toLocal();
  final todayMidnight = DateTime(localNow.year, localNow.month, localNow.day);
  final minutesSinceMidnight = localNow.hour * 60 + localNow.minute;

  // Desired offsets for TODAY's 3 items: 2m, 3h (180m), 5h (300m).
  // Clamp proportionally inside [todayMidnight, localNow] during early morning
  // so today's items stay on today's local calendar date and remain <= now.
  final int offset0Min;
  final int offset1Min;
  final int offset2Min;

  if (minutesSinceMidnight >= 300) {
    offset0Min = 2;
    offset1Min = 180;
    offset2Min = 300;
  } else if (minutesSinceMidnight == 0) {
    offset0Min = 0;
    offset1Min = 0;
    offset2Min = 0;
  } else {
    offset0Min = 2 <= minutesSinceMidnight ? 2 : 0;
    offset1Min = ((minutesSinceMidnight * 2) ~/ 3)
        .clamp(offset0Min, minutesSinceMidnight);
    offset2Min = minutesSinceMidnight;
  }

  final medTime = localNow.subtract(Duration(minutes: offset0Min));
  final waterTime = localNow.subtract(Duration(minutes: offset1Min));
  final glucoseTime = localNow.subtract(Duration(minutes: offset2Min));

  // EARLIER items: strictly on previous calendar days (Yesterday & 2 days ago).
  final yesterdayTime = todayMidnight.subtract(const Duration(hours: 10));
  final twoDaysAgoTime =
      todayMidnight.subtract(const Duration(days: 1, hours: 14));

  return [
    {
      'id': 1,
      'category': 'medication',
      'title': 'Medication reminder',
      'body': 'Time for your evening Metformin 500 mg',
      'created_at': medTime.toUtc().toIso8601String(),
      'is_read': false,
    },
    {
      'id': 2,
      'category': 'water',
      'title': 'Hydration reminder',
      'body': "You're about 800 mL behind your goal today",
      'created_at': waterTime.toUtc().toIso8601String(),
      'is_read': false,
    },
    {
      'id': 3,
      'category': 'glucose',
      'title': 'Reading logged',
      'body': 'Fasting glucose 112 mg/dL — in range',
      'created_at': glucoseTime.toUtc().toIso8601String(),
      'is_read': true,
    },
    {
      'id': 4,
      'category': 'insight',
      'title': 'Weekly insight ready',
      'body': 'Your time in range improved by 4% this week',
      'created_at': yesterdayTime.toUtc().toIso8601String(),
      'is_read': true,
    },
    {
      'id': 5,
      'category': 'risk',
      'title': 'Risk test due',
      'body': "It's been 3 months — consider retaking your test",
      'created_at': twoDaysAgoTime.toUtc().toIso8601String(),
      'is_read': true,
    },
  ];
}
