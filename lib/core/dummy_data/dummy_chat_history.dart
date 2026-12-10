/// Pre-populated dummy JSON for the Chat History module matching Figma
/// `02a · Chat History` (node `124:434`).
///
/// Generates 6 realistic multi-message conversations anchored strictly relative
/// to [now] (never fixed calendar dates, never in the future):
/// - Today: `"Metformin & fasting"` (~2h ago, carries `sources` + `external_refs`)
/// - Today: `"Meal scan — chicken salad"` (~4h ago)
/// - Yesterday: `"Morning highs explained"` (yesterday 9:02 AM)
/// - Yesterday: `"Low-carb breakfast ideas"` (yesterday 8:15 AM)
/// - Previous 7 days: `"Walking after meals"` (~3d ago)
/// - Previous 7 days: `"Medication timing"` (~5d ago)
List<Map<String, dynamic>> dummyChatHistoryJson({DateTime? now}) {
  final ref = (now ?? DateTime.now()).toLocal();
  final todayStart = DateTime(ref.year, ref.month, ref.day);
  final minutesSinceMidnight = ref.hour * 60 + ref.minute;

  // Keep Today's 2 seeded conversations strictly within today and <= ref.
  final int offset1Min;
  final int offset2Min;
  if (minutesSinceMidnight == 0) {
    offset1Min = 0;
    offset2Min = 0;
  } else if (minutesSinceMidnight >= 240) {
    offset1Min = 120;
    offset2Min = 240;
  } else {
    offset1Min = (minutesSinceMidnight ~/ 3).clamp(1, minutesSinceMidnight);
    offset2Min = ((minutesSinceMidnight * 2) ~/ 3)
        .clamp(offset1Min, minutesSinceMidnight);
  }

  final today1 = ref.subtract(Duration(minutes: offset1Min));
  final today2 = ref.subtract(Duration(minutes: offset2Min));

  final yesterday = todayStart.subtract(const Duration(days: 1));
  final yesterday1 =
      DateTime(yesterday.year, yesterday.month, yesterday.day, 9, 2);
  final yesterday2 =
      DateTime(yesterday.year, yesterday.month, yesterday.day, 8, 15);

  final threeDaysAgo = todayStart.subtract(const Duration(days: 3));
  final prev1 =
      DateTime(threeDaysAgo.year, threeDaysAgo.month, threeDaysAgo.day, 18, 30);

  final fiveDaysAgo = todayStart.subtract(const Duration(days: 5));
  final prev2 =
      DateTime(fiveDaysAgo.year, fiveDaysAgo.month, fiveDaysAgo.day, 8, 10);

  Map<String, dynamic> buildConv({
    required String id,
    required String title,
    required String category,
    required DateTime updatedAt,
    required String userPrompt,
    required String assistantReply,
    required String preview,
    List<Map<String, dynamic>>? sources,
    Map<String, dynamic>? externalRefs,
  }) {
    final userTs = updatedAt.subtract(const Duration(minutes: 1));
    return <String, dynamic>{
      'id': id,
      'title': title,
      'preview': preview,
      'category': category,
      'updated_at': updatedAt.toUtc().toIso8601String(),
      'messages': <Map<String, dynamic>>[
        <String, dynamic>{
          'id': '${id}_m1',
          'role': 'user',
          'text': userPrompt,
          'timestamp': userTs.toUtc().toIso8601String(),
        },
        <String, dynamic>{
          'id': '${id}_m2',
          'role': 'assistant',
          'text': assistantReply,
          'timestamp': updatedAt.toUtc().toIso8601String(),
          'sources': ?sources,
          'external_refs': ?externalRefs,
        },
      ],
    };
  }

  return <Map<String, dynamic>>[
    buildConv(
      id: 'conv_metformin_fasting',
      title: 'Metformin & fasting',
      category: 'general',
      updatedAt: today1,
      userPrompt: 'Can I take metformin while intermittent fasting?',
      assistantReply:
          'Generally yes — metformin rarely causes low blood sugar on its own, '
          'so many people tolerate it during intermittent fasting. Taking it '
          'with a meal during your eating window can help ease stomach upset, '
          'and staying hydrated is important. Always check with your doctor '
          'before changing your schedule, especially if you also use insulin.',
      preview:
          'Generally yes — metformin rarely causes low blood sugar on its own…',
      sources: <Map<String, dynamic>>[
        <String, dynamic>{
          'title': 'Standards of Care in Diabetes — 2026',
          'subtitle': 'ADA · Diabetes Care · p.14',
          'match_percent': 89,
        },
        <String, dynamic>{
          'title': 'Metformin — Clinical Use',
          'subtitle': 'WHO Essential Medicines · p.7',
          'match_percent': 84,
        },
      ],
      externalRefs: <String, dynamic>{
        'drug_name': 'Metformin',
        'drug_class': 'Biguanide',
        'trial_title': 'Metformin & Time-Restricted Eating',
        'trial_status': 'Recruiting',
        'trial_id': 'NCT04829104',
      },
    ),
    buildConv(
      id: 'conv_meal_scan_chicken',
      title: 'Meal scan — chicken salad',
      category: 'meal_scan',
      updatedAt: today2,
      userPrompt: "What's the carb count for this grilled chicken salad?",
      assistantReply:
          'This looks like a grilled chicken salad — about 32 g of carbs and '
          '410 kcal. The glycemic load is low, so it shouldn\'t spike your '
          'glucose much. Good choice before a light walk.',
      preview: '~32 g carbs, low glycemic load. Good choice before a walk.',
    ),
    buildConv(
      id: 'conv_morning_highs',
      title: 'Morning highs explained',
      category: 'glucose',
      updatedAt: yesterday1,
      userPrompt: 'Why is my fasting blood sugar higher in the morning?',
      assistantReply:
          'High fasting readings can come from the dawn phenomenon — a natural '
          'early-morning hormone surge that signals your liver to release '
          'glucose. Checking bedtime and waking trends over a few days and '
          'sharing them with your doctor can help pinpoint the cause.',
      preview: 'High fasting readings can come from the dawn phenomenon…',
    ),
    buildConv(
      id: 'conv_low_carb_breakfast',
      title: 'Low-carb breakfast ideas',
      category: 'general',
      updatedAt: yesterday2,
      userPrompt: 'What are some quick low-carb breakfast ideas?',
      assistantReply:
          'Try eggs with spinach, Greek yogurt with nuts, or chia seed pudding '
          'with berries. Pairing protein, healthy fats, and fiber helps keep '
          'morning glucose curves steady.',
      preview: 'Try eggs with spinach, Greek yogurt with nuts, or chia…',
    ),
    buildConv(
      id: 'conv_walking_after_meals',
      title: 'Walking after meals',
      category: 'exercise',
      updatedAt: prev1,
      userPrompt: 'Does walking after dinner actually help glucose spikes?',
      assistantReply:
          'A 10–15 min walk after eating can blunt post-meal glucose spikes '
          'because working muscles absorb glucose more efficiently. Keep it '
          'comfortable and stay hydrated.',
      preview: 'A 10–15 min walk after eating can blunt glucose spikes.',
    ),
    buildConv(
      id: 'conv_medication_timing',
      title: 'Medication timing',
      category: 'medication',
      updatedAt: prev2,
      userPrompt: 'Should I take Metformin before or with food?',
      assistantReply:
          'Taking Metformin with food reduces stomach upset and makes it '
          'easier to stick to a consistent schedule. Ask your pharmacist if '
          'extended-release tablets are a better fit if nausea persists.',
      preview: 'Taking Metformin with food reduces stomach upset.',
    ),
  ];
}
