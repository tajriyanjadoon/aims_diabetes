import '../core/network/api_exception.dart';
import '../models/chat_message_model.dart';
import 'chat_service.dart';

/// A structured canned reply template used by [MockChatService].
class CannedChatReply {
  const CannedChatReply({
    required this.keywords,
    required this.text,
    this.sources,
    this.externalRefs,
  });

  final List<String> keywords;
  final String text;
  final List<ChatSource>? sources;
  final ChatExternalRefs? externalRefs;
}

/// Offline mock implementation of [ChatService] using keyword-matched canned
/// diabetes-education replies and a rotating general fallback.
///
/// - Zero network or LLM calls.
/// - General, non-diagnostic educational content only.
/// - Uses an injectable [clock] (defaulting to [DateTime.now]) so timestamps
///   are always now-relative.
class MockChatService implements ChatService {
  MockChatService({
    this.simulatedDelay = const Duration(milliseconds: 600),
    this.simulateError = false,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now;

  final Duration simulatedDelay;
  final bool simulateError;
  final DateTime Function() _clock;

  int _nextId = 1;
  int _fallbackIndex = 0;
  int _voiceReplyIndex = 0;

  /// Bundled sample audio asset path for `audioplayers` (`AssetSource` prefixes
  /// `assets/` automatically → `assets/audio/assistant_voice_sample.wav`).
  static const String assistantVoiceSampleAsset =
      'audio/assistant_voice_sample.wav';

  /// Duration of [assistantVoiceSampleAsset] in seconds.
  static const int assistantVoiceSampleDurationSeconds = 3;

  /// Rotating canned diabetes-education transcripts paired with the bundled
  /// assistant voice reply.
  static const List<String> cannedVoiceTranscripts = <String>[
    'Staying consistent with meal timing and checking your blood glucose '
        'about two hours after eating can help you see how different foods '
        'affect your levels. Always review recurring spikes with your doctor.',
    'A brisk 15 to 30 minute walk after meals helps your muscles use glucose '
        'more effectively and supports steadier readings. Stay hydrated and '
        'check with your clinician before starting a new routine.',
    'Pairing fiber-rich carbohydrates with lean protein and healthy fats '
        'helps support smoother post-meal glucose curves. Logging meals '
        'alongside your readings is a great way to learn what works best for you.',
  ];

  /// Structured canned replies keyed by topic name for easy inspection/testing.
  static const Map<String, CannedChatReply> cannedTopics =
      <String, CannedChatReply>{
    'medication': CannedChatReply(
      keywords: <String>[
        'metformin',
        'medication',
        'medicine',
        'meds',
        'insulin',
        'pill',
        'dose',
        'fasting',
      ],
      text:
          'Generally yes — metformin rarely causes low blood sugar on its own, '
          'so many people tolerate it during intermittent fasting. Taking it '
          'with a meal during your eating window can help ease stomach upset, '
          'and staying hydrated is important. Always check with your doctor '
          'before changing your schedule, especially if you also use insulin.',
      sources: <ChatSource>[
        ChatSource(
          title: 'Standards of Care in Diabetes — 2026',
          subtitle: 'ADA · Diabetes Care · p.14',
          matchPercent: 89,
        ),
        ChatSource(
          title: 'Metformin — Clinical Use',
          subtitle: 'WHO Essential Medicines · p.7',
          matchPercent: 84,
        ),
      ],
      externalRefs: ChatExternalRefs(
        drugName: 'Metformin',
        drugClass: 'Biguanide',
        trialTitle: 'Metformin & Time-Restricted Eating',
        trialStatus: 'Recruiting',
        trialId: 'NCT04829104',
      ),
    ),
    'glucose': CannedChatReply(
      keywords: <String>[
        'glucose',
        'sugar',
        'blood',
        'reading',
        'high',
        'low',
        'spike',
        'a1c',
      ],
      text:
          'Tracking fasting and post-meal glucose readings helps you and your '
          'care team spot patterns over time. Factors like meal composition, '
          'stress, sleep, and activity can all influence readings. If you '
          'notice frequent highs or lows, share your log with your doctor for '
          'personalized guidance.',
      sources: <ChatSource>[
        ChatSource(
          title: 'Glycemic Goals and Monitoring',
          subtitle: 'ADA Standards of Care · Section 6',
          matchPercent: 87,
        ),
        ChatSource(
          title: 'Self-Monitoring of Blood Glucose',
          subtitle: 'CDC Diabetes Education · p.4',
          matchPercent: 81,
        ),
      ],
    ),
    'exercise': CannedChatReply(
      keywords: <String>[
        'exercise',
        'walk',
        'workout',
        'activity',
        'run',
        'gym',
        'steps',
      ],
      text:
          'Regular physical activity — even a brisk 15–30 minute walk after '
          'meals — helps muscles use glucose more efficiently. Stay hydrated '
          'and check how your body responds before and after workouts. Check '
          'with your doctor before starting a new or more intense routine.',
      sources: <ChatSource>[
        ChatSource(
          title: 'Physical Activity and Diabetes',
          subtitle: 'ADA Clinical Guidelines · Section 5',
          matchPercent: 85,
        ),
      ],
    ),
    'meal': CannedChatReply(
      keywords: <String>[
        'meal',
        'carb',
        'food',
        'snack',
        'breakfast',
        'lunch',
        'dinner',
        'eat',
        'diet',
      ],
      text:
          'Pairing fiber-rich carbohydrates (like oats, legumes, or berries) '
          'with lean protein and healthy fats can help support steadier '
          'post-meal glucose curves. Logging meals alongside your readings in '
          'the Meals tab is a helpful way to learn which foods work best for '
          'you; a registered dietitian or doctor can tailor a meal plan.',
      sources: <ChatSource>[
        ChatSource(
          title: 'Nutrition Therapy for Adults With Diabetes',
          subtitle: 'ADA Consensus Report · p.11',
          matchPercent: 86,
        ),
      ],
    ),
    'water': CannedChatReply(
      keywords: <String>[
        'water',
        'hydrat',
        'drink',
        'fluid',
        'thirst',
      ],
      text:
          'Staying well hydrated helps your kidneys clear excess glucose and '
          'supports overall energy. Plain water or unsweetened herbal tea are '
          'great everyday choices. If you have kidney or heart conditions with '
          'fluid limits, follow your doctor’s daily hydration target.',
      sources: <ChatSource>[
        ChatSource(
          title: 'Hydration & Metabolic Health',
          subtitle: 'NIDDK Healthy Living · p.3',
          matchPercent: 82,
        ),
      ],
    ),
    'risk': CannedChatReply(
      keywords: <String>[
        'risk',
        'prediabetes',
        'cdc',
        'screen',
        'prevent',
      ],
      text:
          'Screening tools such as the CDC Prediabetes Risk Test estimate risk '
          'from factors like age, family history, activity level, and BMI. '
          'They are educational screening tools only — not a medical '
          'diagnosis. A clinician can confirm status with lab tests like HbA1c '
          'or fasting plasma glucose.',
      sources: <ChatSource>[
        ChatSource(
          title: 'National Diabetes Prevention Program',
          subtitle: 'CDC · Risk Screening Guide',
          matchPercent: 88,
        ),
      ],
    ),
  };

  /// Rotating general fallbacks when no topic keyword matches (no sources).
  static const List<String> fallbackReplies = <String>[
    'Thanks for asking! I can share general diabetes-education tips on '
        'medications, blood glucose trends, meals, exercise, hydration, or '
        'prediabetes risk. For personal medical advice, always check with your '
        'doctor.',
    'That’s a great topic to explore. Try asking about a specific area such '
        'as metformin, meal carbs, post-meal walks, or glucose monitoring — '
        'and remember to consult your healthcare provider for individualized '
        'care.',
    'I’m here to help with everyday diabetes self-management questions '
        '(meds, meals, activity, water, and readings). Note that my replies '
        'are general educational information and not a medical diagnosis.',
  ];

  String _genId(String prefix) => '${prefix}_${_nextId++}';

  String _firstName(String? userName) {
    final trimmed = userName?.trim() ?? '';
    if (trimmed.isEmpty) return '';
    return trimmed.split(RegExp(r'\s+')).first;
  }

  @override
  List<ChatMessage> initialMessages({String? userName}) {
    final first = _firstName(userName);
    final greeting = first.isNotEmpty ? 'Hi $first' : 'Hi there';
    return <ChatMessage>[
      ChatMessage(
        id: _genId('welcome'),
        role: ChatRole.assistant,
        text: '$greeting — I\'m your AIMS assistant. Ask me anything about '
            'managing your diabetes: medications, meals, or your glucose '
            'readings.',
        timestamp: _clock(),
      ),
    ];
  }

  @override
  Future<ChatMessage> sendMessage(String text) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    if (simulateError) {
      throw ApiException(
        'Unable to reach the assistant right now. Please try again.',
        statusCode: 503,
      );
    }

    final normalized = text.trim().toLowerCase();
    CannedChatReply? bestMatch;
    var bestScore = 0;

    for (final entry in cannedTopics.values) {
      var score = 0;
      for (final keyword in entry.keywords) {
        if (RegExp('\\b${RegExp.escape(keyword)}').hasMatch(normalized)) {
          score++;
        }
      }
      if (score > bestScore) {
        bestScore = score;
        bestMatch = entry;
      }
    }

    if (bestMatch != null) {
      return ChatMessage(
        id: _genId('assistant'),
        role: ChatRole.assistant,
        text: bestMatch.text,
        timestamp: _clock(),
        sources: bestMatch.sources,
        externalRefs: bestMatch.externalRefs,
      );
    }

    final fallback = fallbackReplies[_fallbackIndex];
    _fallbackIndex = (_fallbackIndex + 1) % fallbackReplies.length;
    return ChatMessage(
      id: _genId('assistant'),
      role: ChatRole.assistant,
      text: fallback,
      timestamp: _clock(),
    );
  }

  @override
  Future<ChatMessage> sendVoiceMessage({
    required String audioPath,
    required int durationSeconds,
  }) async {
    if (simulatedDelay > Duration.zero) {
      await Future<void>.delayed(simulatedDelay);
    }

    if (simulateError) {
      throw ApiException(
        'Unable to reach the assistant right now. Please try again.',
        statusCode: 503,
      );
    }

    final transcript = cannedVoiceTranscripts[_voiceReplyIndex];
    _voiceReplyIndex = (_voiceReplyIndex + 1) % cannedVoiceTranscripts.length;

    return ChatMessage(
      id: _genId('assistant_voice'),
      role: ChatRole.assistant,
      text: transcript,
      timestamp: _clock(),
      kind: ChatMessageKind.voice,
      audioPath: assistantVoiceSampleAsset,
      isAssetAudio: true,
      durationSeconds: assistantVoiceSampleDurationSeconds,
      transcript: transcript,
    );
  }
}
